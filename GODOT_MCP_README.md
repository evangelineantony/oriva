# Godot MCP Pro — Complete MCP Server & Editor Plugin Package

This package allows AI assistants (**Antigravity**, **Cursor**, **Claude Desktop**, **VS Code / Cline**, **Windsurf**, etc.) to control, inspect, and develop inside the **Godot 4** editor using 177+ Model Context Protocol (MCP) tools.

---

## 📦 Package Contents

```text
godot-mcp-bundle/
├── addons/
│   └── godot_mcp/            # Godot 4 Editor Addon (GDScript)
├── server/
│   ├── index.js              # Node.js MCP stdio-to-websocket bridge server
│   ├── tools_catalog.json    # Complete definitions and schemas for 177+ tools
│   ├── package.json          # Node.js dependencies
│   └── node_modules/         # Pre-bundled dependencies (ready to run, no npm install required)
└── README.md                 # Setup instructions
```

---

## ⚙️ How It Works

```
┌──────────────────────────────────────────────────────────┐
│  AI Assistant (Cursor / Claude / Antigravity / Cline)    │
└────────────────────────────┬─────────────────────────────┘
                             │  MCP (JSON-RPC over stdio)
┌────────────────────────────▼─────────────────────────────┐
│  Node.js MCP Server Bridge (server/index.js)             │
└────────────────────────────┬─────────────────────────────┘
                             │  WebSocket (ws://127.0.0.1:6505)
┌────────────────────────────▼─────────────────────────────┐
│  Godot 4 Editor Addon (addons/godot_mcp/)                │
│  (Executes 177+ tools live inside Godot with Undo/Redo)  │
└──────────────────────────────────────────────────────────┘
```

1. The **Node.js MCP server** (`server/index.js`) listens on `ws://127.0.0.1:6505` and communicates with your AI assistant over standard input/output (`stdio`).
2. The **Godot Plugin** (`addons/godot_mcp`) connects to `ws://127.0.0.1:6505` from inside Godot.
3. Whenever the AI calls any tool (e.g. `create_scene`, `add_node`, `simulate_key`, `play_scene`), the request is forwarded to Godot, executed with Undo/Redo support, and the result is returned to the AI.

---

## 🚀 Setup Instructions

### Step 1: Install the Godot Plugin in your Godot Project

1. Copy the `addons/godot_mcp` folder into your Godot project's root folder:
   ```text
   YourGodotProject/
   ├── addons/
   │   └── godot_mcp/
   ├── project.godot
   └── ...
   ```
2. Open your project in the **Godot 4 Editor**.
3. Go to **Project > Project Settings > Plugins**.
4. Check the **Enable** checkbox next to **Godot MCP Pro**.
5. Look at Godot's **Output** panel at the bottom; you should see:
   ```text
   [MCP] Registered 185 commands
   [MCP] Connecting to ports 6505-6514
   ```

---

### Step 2: Configure Your IDE / AI Client

Extract this ZIP somewhere permanent on your machine (for example: `C:\godot-mcp` or `C:\Users\<username>\godot-mcp`).

Ensure **Node.js** (v18+) is installed on your computer.

#### 1. Cursor IDE
Open **Cursor Settings > Features > MCP**, click **Add New MCP Server**:
* **Name:** `godot-mcp`
* **Type:** `command`
* **Command:** `node C:/path/to/server/index.js`

Or edit `~/.cursor/mcp.json` or `.cursor/mcp.json`:
```json
{
  "mcpServers": {
    "godot-mcp": {
      "command": "node",
      "args": ["C:/path/to/server/index.js"]
    }
  }
}
```

#### 2. Claude Desktop
Edit your Claude configuration file:
* **Windows:** `%APPDATA%\Claude\claude_desktop_config.json`
* **macOS:** `~/Library/Application Support/Claude/claude_desktop_config.json`

Add:
```json
{
  "mcpServers": {
    "godot-mcp": {
      "command": "node",
      "args": ["C:/path/to/server/index.js"]
    }
  }
}
```

#### 3. VS Code (Cline / Roo Code / Continue)
In Cline / Roo Code settings under **MCP Servers**:
```json
{
  "mcpServers": {
    "godot-mcp": {
      "command": "node",
      "args": ["C:/path/to/server/index.js"]
    }
  }
}
```

#### 4. Windsurf
Edit `~/.codeium/windsurf/mcp_config.json`:
```json
{
  "mcpServers": {
    "godot-mcp": {
      "command": "node",
      "args": ["C:/path/to/server/index.js"]
    }
  }
}
```

#### 5. Google Antigravity
Edit `~/.gemini/config/mcp_config.json`:
```json
{
  "mcpServers": {
    "godot-mcp": {
      "command": "node",
      "args": ["C:/path/to/server/index.js"]
    }
  }
}
```

---

## 🛠️ Available Tools Summary

Over 177 tools are exposed across 26 categories:
* **Project:** `get_project_info`, `get_filesystem_tree`, `get_project_settings`, `set_project_setting`, `add_autoload`
* **Scenes:** `create_scene`, `open_scene`, `save_scene`, `play_scene`, `stop_scene`
* **Nodes:** `add_node`, `delete_node`, `update_property`, `get_node_properties`, `set_anchor_preset`
* **3D:** `add_mesh_instance`, `setup_lighting`, `set_material_3d`, `setup_environment`, `setup_camera_3d`
* **Physics:** `setup_collision`, `setup_physics_body`, `set_physics_layers`
* **Animation:** `create_animation`, `add_animation_track`, `set_animation_keyframe`
* **Playtesting & Input:** `simulate_key`, `simulate_mouse_click`, `simulate_action`, `get_game_screenshot`, `capture_frames`, `get_game_scene_tree`, `get_game_node_properties`
* **Shaders, Audio, Tilemaps, Themes, Navigation, Profiling, and Tests.**
