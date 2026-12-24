# 🪄 Infinite Yield RV (Remake Version)

<div align="center">
  <img src="https://raw.githubusercontent.com/tlredz/iy-remake/refs/heads/main/images/halloween_comparasion.jpg" width="1000" height="440">
</div>

> [!IMPORTANT]
> **Infinite Yield RV** was built using a modular structure.
> To compile the code, you must use a Lua/Luau bundler (darklua recommended), or run it locally by placing the project inside your executor's folder.

> [!TIP]
> Suggestions and pull requests are highly welcome! Feel free to contribute to improve and fix the project.

> [!WARNING]
> **AI Use** AI was used to fix, reorganize, and rebuild some code. (This does not mean that the entire project was scrutinized by AI.)

> [!NOTE]
> Models used: Claude (Sonnet 5.5, Haiku 5.5, Opus 5.6), Chat GPT (6.1 Sol)

## 📌 About
- **Infinite Yield** is a feature-rich admin command panel designed for Roblox games.
- **Infinite Yield RV** is a completely rewritten remake focused on modern practices.

- 🔹 **Original Project:** Created by [EdgeIY](https://github.com/EdgeIY)
- 🔹 **Remake Version:** Developed by [tlredz](https://github.com/tlredz) (Redz Hub Team)
- 🔹 **Key Features:** Open-Source, Lightweight, and Optimized  

---

## 🚀 Getting Started

To load and run the compiled version of **Infinite Yield RV**, execute the following script:

```lua
loadstring(game:HttpGet("https://github.com/tlredz/iy-remake/releases/latest/download/compiled.luau"))()
```
## 💻 Running Locally (Development)
To run and test the project locally, clone or download the repository and place it inside your executor's folder using the following structure:
 * your_executor/
   * workspace/
     * iy-remake/
     * rbxBundle.luau *(optional)*

After setting up the directory, you can execute the script using the bootstrap code below:

```luau
-- Fetching the Luau bundler environment
-- This bundle allows you to use a modular file structure (require) locally.

-- Optional: Load the bundle from your local workspace folder instead:
-- local bundle = loadstring(readfile("rbxBundle.luau"))()

-- Fetching the Luau bundle directly from the GitHub repository:
local bundle = loadstring(game:HttpGet("https://raw.githubusercontent.com/tlredz/projects/refs/heads/main/rbxBundle.luau"))()

-- Creating a environment chunk to handle 'require' statements.
-- If you renamed the project folder, change "iy-remake" to your folder's name.
local require = bundle.new("iy-remake").require

-- import infinite yield core
local infiniteYield = require("./src/core")

-- Initializing and configuring the Logger Utility
local logger = require("./src/utils/logger")

logger:enable() -- Ensures the logger is enabled
logger:log("Hello from Infinite Yield!")

infiniteYield:boot()
```