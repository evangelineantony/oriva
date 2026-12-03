import { Server } from "@modelcontextprotocol/sdk/server/index.js";
import { StdioServerTransport } from "@modelcontextprotocol/sdk/server/stdio.js";
import {
  CallToolRequestSchema,
  ListToolsRequestSchema,
} from "@modelcontextprotocol/sdk/types.js";
import { WebSocketServer } from "ws";
import fs from "fs";
import path from "path";
import { fileURLToPath } from "url";

const __filename = fileURLToPath(import.meta.url);
const __dirname = path.dirname(__filename);

// Load tools catalog
const catalogPath = path.join(__dirname, "tools_catalog.json");
let toolsCatalog = {};
if (fs.existsSync(catalogPath)) {
  try {
    toolsCatalog = JSON.parse(fs.readFileSync(catalogPath, "utf-8"));
  } catch (err) {
    console.error("Failed to read tools_catalog.json:", err);
  }
}

const WS_PORT = parseInt(process.env.GODOT_MCP_PORT || "6505", 10);
let activeGodotSocket = null;
let nextRequestId = 1;
const pendingRequests = new Map(); // id -> { resolve, reject, timer }

// Start WebSocket server for Godot
const wss = new WebSocketServer({ port: WS_PORT });

wss.on("listening", () => {
  // Use stderr for logging so stdout remains clean for MCP stdio JSON-RPC
  console.error(`[Godot-MCP Bridge] Listening for Godot editor on ws://127.0.0.1:${WS_PORT}`);
});

wss.on("connection", (ws, req) => {
  console.error(`[Godot-MCP Bridge] Godot editor connected from ${req.socket.remoteAddress}`);
  activeGodotSocket = ws;

  ws.on("message", (data) => {
    let msg;
    try {
      msg = JSON.parse(data.toString());
    } catch (e) {
      console.error("[Godot-MCP Bridge] Error parsing message from Godot:", e);
      return;
    }

    // Handle ping from Godot
    if (msg.method === "ping") {
      ws.send(JSON.stringify({ jsonrpc: "2.0", result: "pong" }));
      return;
    }

    // Handle responses to our tool executions
    if (msg.id !== undefined && pendingRequests.has(msg.id)) {
      const { resolve, timer } = pendingRequests.get(msg.id);
      clearTimeout(timer);
      pendingRequests.delete(msg.id);
      resolve(msg);
      return;
    }
  });

  ws.on("close", (code, reason) => {
    console.error(`[Godot-MCP Bridge] Godot editor disconnected (code: ${code})`);
    if (activeGodotSocket === ws) {
      activeGodotSocket = null;
    }
    // Reject any pending requests
    for (const [id, { reject, timer }] of pendingRequests.entries()) {
      clearTimeout(timer);
      reject(new Error("Godot editor disconnected while executing command"));
    }
    pendingRequests.clear();
  });

  ws.on("error", (err) => {
    console.error("[Godot-MCP Bridge] WebSocket error:", err);
  });
});

wss.on("error", (err) => {
  console.error("[Godot-MCP Bridge] Server error:", err);
});

// Helper to send command to Godot and wait for response
function sendGodotCommand(method, params, timeoutMs = 20000) {
  return new Promise((resolve, reject) => {
    if (!activeGodotSocket || activeGodotSocket.readyState !== 1) {
      return reject(
        new Error(
          `Godot editor is not connected on port ${WS_PORT}. Please open your Godot project and enable the 'Godot MCP Pro' plugin in Project Settings > Plugins.`
        )
      );
    }

    const id = nextRequestId++;
    const request = {
      jsonrpc: "2.0",
      id,
      method,
      params: params || {},
    };

    const timer = setTimeout(() => {
      if (pendingRequests.has(id)) {
        pendingRequests.delete(id);
        reject(new Error(`Command '${method}' timed out after ${timeoutMs / 1000}s waiting for Godot response.`));
      }
    }, timeoutMs);

    pendingRequests.set(id, { resolve, reject, timer });

    try {
      activeGodotSocket.send(JSON.stringify(request));
    } catch (err) {
      clearTimeout(timer);
      pendingRequests.delete(id);
      reject(err);
    }
  });
}

// Build MCP Server
const server = new Server(
  {
    name: "godot-mcp-pro",
    version: "1.16.0",
  },
  {
    capabilities: {
      tools: {},
    },
  }
);

// Map tools catalog to MCP tool definitions
server.setRequestHandler(ListToolsRequestSchema, async () => {
  const tools = [];

  for (const [name, info] of Object.entries(toolsCatalog)) {
    const properties = {};
    const required = [];

    if (info.parameters) {
      for (const [pName, pConfig] of Object.entries(info.parameters)) {
        let schemaType = "string";
        if (pConfig.type === "integer") schemaType = "integer";
        else if (pConfig.type === "number") schemaType = "number";
        else if (pConfig.type === "boolean") schemaType = "boolean";
        else if (pConfig.type === "array") schemaType = "array";
        else if (pConfig.type === "object") schemaType = "object";

        properties[pName] = {
          type: schemaType,
          description: `Parameter ${pName}`,
        };

        if (pConfig.required) {
          required.push(pName);
        }
      }
    }

    tools.push({
      name,
      description: info.description || `Godot MCP tool: ${name}`,
      inputSchema: {
        type: "object",
        properties,
        required,
      },
    });
  }

  return { tools };
});

server.setRequestHandler(CallToolRequestSchema, async (request) => {
  const { name, arguments: args } = request.params;

  try {
    const response = await sendGodotCommand(name, args || {});
    if (response.error) {
      return {
        isError: true,
        content: [
          {
            type: "text",
            text: `Godot MCP Error (${response.error.code}): ${response.error.message}\n${JSON.stringify(response.error.data || {}, null, 2)}`,
          },
        ],
      };
    }

    return {
      content: [
        {
          type: "text",
          text: typeof response.result === "string" ? response.result : JSON.stringify(response.result, null, 2),
        },
      ],
    };
  } catch (err) {
    return {
      isError: true,
      content: [
        {
          type: "text",
          text: `Failed to execute ${name}: ${err.message}`,
        },
      ],
    };
  }
});

async function main() {
  const transport = new StdioServerTransport();
  await server.connect(transport);
  console.error("[Godot-MCP Bridge] MCP stdio server started");
}

main().catch((err) => {
  console.error("[Godot-MCP Bridge] Fatal error:", err);
  process.exit(1);
});
