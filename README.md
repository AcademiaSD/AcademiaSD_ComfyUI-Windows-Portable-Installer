# ComfyUI Portable Installer for Windows

**One-click, fully portable [ComfyUI](https://github.com/Comfy-Org/ComfyUI) for Windows, powered by [uv](https://github.com/astral-sh/uv).** No need to install Python or Git, and no administrator rights: everything stays inside one folder.

By [AcademiaSD](https://www.youtube.com/@Academia_SD) · [Español](#español) · [Linux version](https://github.com/AcademiaSD/AcademiaSD_ComfyUI-Linux-Portable-Installer)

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
| `Update_ComfyUI.bat` | Actualiza ComfyUI |

### Convertir una instalación antigua

1. Cierra ComfyUI. Necesitas 20 GB libres.
2. Descomprime el ZIP **al lado** de tu carpeta `ComfyUI`, no dentro.
3. Ejecuta `5_Convert_Old_ComfyUI.bat`. No ejecutes el número 1.

El Python y los `.bat` antiguos pasan a `_old\`, no se borran. Si ComfyUI no puede arrancar tras la conversión, vuelve el Python antiguo (la actualización del código de ComfyUI no se deshace). Borra `_old\` cuando compruebes que todo funciona.
