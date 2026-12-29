# ComfyUI Portable Installer for Windows

**One-click, fully portable [ComfyUI](https://github.com/Comfy-Org/ComfyUI) for Windows, powered by [uv](https://github.com/astral-sh/uv).** No need to install Python or Git, and no administrator rights: everything stays inside one folder.

By [AcademiaSD](https://www.youtube.com/@Academia_SD) · [Español](#español) · [Linux version](https://github.com/AcademiaSD/AcademiaSD_ComfyUI-Linux-Portable-Installer) · [Mac version (beta)](https://github.com/AcademiaSD/AcademiaSD_ComfyUI-Mac-Portable-Installer)

> Windows only. This is a community installer, not an official ComfyUI project.

### [⬇ Download ZIP](https://github.com/AcademiaSD/AcademiaSD_ComfyUI-Windows-Portable-Installer/archive/refs/heads/main.zip)

## Features

- **Automatic hardware detection**: chooses the PyTorch build for your GPU (NVIDIA, AMD, Intel Arc or CPU).
- **Portable**: Python, uv and, if needed, Git are downloaded into the folder. To uninstall, delete the folder.
- **ComfyUI-Manager included**, with the classic interface and the *Unload* and *Clear cache* buttons.
- **Optional Triton + SageAttention**, with versions selected automatically.
- **Converts and repairs old installations** (`venv` or official portable) while keeping your models, custom nodes, inputs, outputs and workflows.
- **Windows editors** for model folders and launch options, in English and Spanish.
- **Compatible with the official updater** (`update\update_comfyui.bat`).

## Quick start

1. Download the ZIP and extract **everything** into an empty folder with a short path, for example `C:\AI\ComfyUI`.
2. Run `1_Install_ComfyUI_AcademiaSD.bat`.
3. Start ComfyUI with `run_ComfyUI.bat`, which the installer creates.

An internet connection is required, and the first installation downloads several GB.

## Files

| File | What it does |
|---|---|
| `1_Install_ComfyUI_AcademiaSD.bat` | Installs ComfyUI from scratch |
| `2_Install_Triton_SageAttention.bat` | Optional: Triton + SageAttention (NVIDIA RTX 20 or newer) |
| `3_Edit_Model_Paths.bat` | Use models from Forge, A1111, another ComfyUI or a central folder |
| `4_Launch_Options.bat` | Check boxes for the launch options, with an AUTO button for your hardware |
| `5_Convert_Old_ComfyUI.bat` | Converts or repairs an old installation |
| `6_Extra_Tools.bat` | Menu: install a custom node from its URL, or the ComfyUI MCP for AI agents |
| `Update_ComfyUI.bat` | Updates ComfyUI |

## Convert an old installation

1. Close ComfyUI. You need 20 GB of free space.
2. Extract the ZIP **next to** your `ComfyUI` folder, not inside it:

   ```
   MyFolder\
   ├── ComfyUI\
   ├── _tools\
   └── 5_Convert_Old_ComfyUI.bat
   ```
3. Run `5_Convert_Old_ComfyUI.bat`. Do not run number 1.

The old Python and `.bat` files are moved to `_old\`, not deleted. If ComfyUI cannot start after the conversion, the old Python is put back (the ComfyUI code update is not reverted). Delete `_old\` once you have checked that everything works.

## Extra tools

Run `6_Extra_Tools.bat` and choose an option (option 3 switches between English and Spanish):

1. **Install a custom node from its URL**, with or without `.git` (for example `https://github.com/AcademiaSD/comfyui_AcademiaSD`). It also installs the packages of the node without replacing your PyTorch. If the node is already installed, it offers to update it. Custom nodes run code on your PC: install only those you trust.
2. **Install or update the ComfyUI MCP**, to control your ComfyUI from Claude Code, Codex, Claude Desktop, Cursor and other AI agents. It installs the official [comfy-mcp](https://github.com/Comfy-Org/comfy-mcp) (beta) in its own environment and shows the data to connect your agent, also saved in `_tools\mcp\MCP_connection.txt`.
   - Most agents start the MCP by themselves: no IP, user or password.
   - For agents that ask for a URL, open `run_MCP_Server.bat` and use `http://127.0.0.1:8765/mcp` (Streamable HTTP). It has no password, so it only accepts connections from the same PC.
   - ComfyUI must be open. If you move the folder, run the option again.

## Other versions

| System | Repository | Download |
|---|---|---|
| Linux | [AcademiaSD_ComfyUI-Linux-Portable-Installer](https://github.com/AcademiaSD/AcademiaSD_ComfyUI-Linux-Portable-Installer) | [ZIP](https://github.com/AcademiaSD/AcademiaSD_ComfyUI-Linux-Portable-Installer/archive/refs/heads/main.zip) |
| Mac (beta) | [AcademiaSD_ComfyUI-Mac-Portable-Installer](https://github.com/AcademiaSD/AcademiaSD_ComfyUI-Mac-Portable-Installer) | [ZIP](https://github.com/AcademiaSD/AcademiaSD_ComfyUI-Mac-Portable-Installer/archive/refs/heads/main.zip) |

---

## Español

**ComfyUI para Windows, totalmente portable y con un clic, gracias a [uv](https://github.com/astral-sh/uv).** Sin instalar Python ni Git y sin permisos de administrador: todo queda dentro de una carpeta.

> Solo para Windows. Es un instalador de la comunidad, no un proyecto oficial de ComfyUI.

### [⬇ Descargar ZIP](https://github.com/AcademiaSD/AcademiaSD_ComfyUI-Windows-Portable-Installer/archive/refs/heads/main.zip)

### Características

- **Detección automática del equipo**: elige el PyTorch adecuado para tu GPU (NVIDIA, AMD, Intel Arc o CPU).
- **Portable**: Python, uv y, si hace falta, Git se descargan en la carpeta. Para desinstalar, borra la carpeta.
- **ComfyUI-Manager incluido**, con la interfaz clásica y los botones *Unload* y *Clear cache*.
- **Triton + SageAttention opcionales**, con selección automática de versiones.
- **Convierte y repara instalaciones antiguas** (`venv` o portable oficial) conservando modelos, nodos, inputs, outputs y workflows.
- **Editores con ventana** para las carpetas de modelos y las opciones de lanzamiento, en español e inglés.
- **Compatible con el actualizador oficial** (`update\update_comfyui.bat`).

### Instalación

1. Descarga el ZIP y descomprímelo **entero** en una carpeta vacía con ruta corta, por ejemplo `C:\IA\ComfyUI`.
2. Ejecuta `1_Install_ComfyUI_AcademiaSD.bat`.
3. Inicia ComfyUI con `run_ComfyUI.bat`, que crea el instalador.

Hace falta conexión a internet, y la primera instalación descarga varios GB.

### Archivos

| Archivo | Para qué sirve |
|---|---|
| `1_Install_ComfyUI_AcademiaSD.bat` | Instala ComfyUI desde cero |
| `2_Install_Triton_SageAttention.bat` | Opcional: Triton + SageAttention (NVIDIA RTX 20 o superior) |
| `3_Edit_Model_Paths.bat` | Usa los modelos de Forge, A1111, otro ComfyUI o una carpeta central |
| `4_Launch_Options.bat` | Casillas para las opciones de lanzamiento, con botón AUTO según tu equipo |
| `5_Convert_Old_ComfyUI.bat` | Convierte o repara una instalación antigua |
| `6_Extra_Tools.bat` | Menú: instalar un custom node con su URL, o el MCP de ComfyUI para agentes de IA |
| `Update_ComfyUI.bat` | Actualiza ComfyUI |

### Convertir una instalación antigua

1. Cierra ComfyUI. Necesitas 20 GB libres.
2. Descomprime el ZIP **al lado** de tu carpeta `ComfyUI`, no dentro.
3. Ejecuta `5_Convert_Old_ComfyUI.bat`. No ejecutes el número 1.

El Python y los `.bat` antiguos pasan a `_old\`, no se borran. Si ComfyUI no puede arrancar tras la conversión, vuelve el Python antiguo (la actualización del código de ComfyUI no se deshace). Borra `_old\` cuando compruebes que todo funciona.

### Herramientas extra

Ejecuta `6_Extra_Tools.bat` y elige una opción (la 3 cambia entre español e inglés):

1. **Instalar un custom node con su URL**, con o sin `.git` (por ejemplo `https://github.com/AcademiaSD/comfyui_AcademiaSD`). También instala los paquetes del nodo sin cambiar tu PyTorch. Si ya está instalado, ofrece actualizarlo. Los custom nodes ejecutan código en tu PC: instala solo los que sean de confianza.
2. **Instalar o actualizar el MCP de ComfyUI**, para controlar tu ComfyUI desde Claude Code, Codex, Claude Desktop, Cursor y otros agentes de IA. Instala el oficial [comfy-mcp](https://github.com/Comfy-Org/comfy-mcp) (beta) en su propio entorno y muestra los datos para conectar tu agente, que también guarda en `_tools\mcp\MCP_connection.txt`.
   - La mayoría de agentes inician el MCP ellos mismos: sin IP, usuario ni clave.
   - Para los agentes que piden una URL, abre `run_MCP_Server.bat` y usa `http://127.0.0.1:8765/mcp` (Streamable HTTP). No tiene clave, por eso solo acepta conexiones del mismo PC.
   - ComfyUI tiene que estar abierto. Si mueves la carpeta, repite la opción.

### Otras versiones

| Sistema | Repositorio | Descarga |
|---|---|---|
| Linux | [AcademiaSD_ComfyUI-Linux-Portable-Installer](https://github.com/AcademiaSD/AcademiaSD_ComfyUI-Linux-Portable-Installer) | [ZIP](https://github.com/AcademiaSD/AcademiaSD_ComfyUI-Linux-Portable-Installer/archive/refs/heads/main.zip) |
| Mac (beta) | [AcademiaSD_ComfyUI-Mac-Portable-Installer](https://github.com/AcademiaSD/AcademiaSD_ComfyUI-Mac-Portable-Installer) | [ZIP](https://github.com/AcademiaSD/AcademiaSD_ComfyUI-Mac-Portable-Installer/archive/refs/heads/main.zip) |
