ComfyUI Portable Installer (uv) - by AcademiaSD
https://www.youtube.com/@Academia_SD
Linux: https://github.com/AcademiaSD/AcademiaSD_ComfyUI-Linux-Portable-Installer
Mac (beta): https://github.com/AcademiaSD/AcademiaSD_ComfyUI-Mac-Portable-Installer
=====================================================================

[EN] HOW TO USE
 1. Extract the whole ZIP (including _tools) in an empty folder with a short path (e.g. C:\AI\ComfyUI)
 2. Run 1_Install_ComfyUI_AcademiaSD.bat
    - Detects your GPU and installs the PyTorch build recommended by the
      official ComfyUI docs (NVIDIA RTX: cu130 | GTX 10/older: cu126 |
      AMD RDNA2+ on Windows 11: ROCm | Intel Arc: XPU | otherwise CPU)
    - Python and Git are downloaded portable: no admin, nothing installed
 3. Start ComfyUI with run_ComfyUI.bat
 4. Optional: 2_Install_Triton_SageAttention.bat (NVIDIA RTX 20 or newer).
    Versions are chosen automatically and run_ComfyUI.bat enables
    --use-sage-attention by itself.
 5. Update with Update_ComfyUI.bat (or the official update\update_comfyui.bat)
 6. Optional: 3_Edit_Model_Paths.bat = window to edit extra_model_paths.yaml
    (use the models of Forge Neo, A1111, another ComfyUI or a central folder).
    One row per model type (checkpoints, diffusion_models, vae, loras,
    text_encoders, controlnet, upscale_models...), folder browser, existence
    check, English/Spanish tabs, Save (keeps a .bak).
 7. Optional: 4_Launch_Options.bat = window with check boxes for the launch
    options (--fast, --lowvram, --reserve-vram, --cache-none, --fast-disk...).
    AUTO marks the best ones for your GPU, VRAM, RAM and disks; you can change
    them by hand. Save Config applies them to run_ComfyUI.bat (updates keep
    them) and Restore Default goes back to the installer options.
 8. Optional: 6_Extra_Tools.bat = menu with extra tools (English/Spanish):
    1 = install (or update) a custom node from its URL, with its packages.
    2 = install (or update) the official ComfyUI MCP to control ComfyUI from
        AI agents (Claude Code, Codex, Claude Desktop, Cursor...). It shows the
        data to connect the agent. For agents that ask for a URL: open
        run_MCP_Server.bat and use http://127.0.0.1:8765/mcp (no user, no
        password, only from this PC).

 CONVERT / REPAIR AN OLD COMFYUI (manual with venv, or official portable)
  - Close ComfyUI and extract the ZIP NEXT TO your ComfyUI folder:
      MyFolder\ComfyUI\   MyFolder\_tools\   MyFolder\5_Convert_Old_ComfyUI.bat
  - Run 5_Convert_Old_ComfyUI.bat (do not run number 1). 20 GB free needed.
  - Models, custom nodes, inputs, outputs and workflows are not touched.
  - Creates the new Python with uv, reinstalls the packages you had, installs
    what your nodes are missing, updates ComfyUI and tests that it starts.
  - The old Python and the old .bat files go to _old\ (delete it when
    everything works). If ComfyUI cannot start, the old Python comes back.

 ComfyUI-Manager (built into ComfyUI) runs with the CLASSIC interface:
 use the "Manager" button in the top bar. Next to it: "Unload" (unload models)
 and "Clear cache" (free models and node cache).
 To uninstall: delete the folder.

[ES] COMO SE USA
 1. Descomprime el ZIP completo (con _tools) en una carpeta vacia con ruta corta (ej. C:\IA\ComfyUI)
 2. Ejecuta 1_Install_ComfyUI_AcademiaSD.bat
    - Detecta tu GPU e instala el PyTorch recomendado por la documentacion
      oficial de ComfyUI (NVIDIA RTX: cu130 | GTX 10/anteriores: cu126 |
      AMD RDNA2+ en Windows 11: ROCm | Intel Arc: XPU | si no, CPU)
    - Python y Git se descargan en version portable: sin admin, sin instalar nada
 3. Inicia ComfyUI con run_ComfyUI.bat
 4. Opcional: 2_Install_Triton_SageAttention.bat (NVIDIA RTX 20 o superior).
    Las versiones se eligen solas y run_ComfyUI.bat activa
    --use-sage-attention automaticamente.
 5. Actualiza con Update_ComfyUI.bat (o con el oficial update\update_comfyui.bat)
 6. Opcional: 3_Edit_Model_Paths.bat = ventana para editar extra_model_paths.yaml
    (usar los modelos de Forge Neo, A1111, otro ComfyUI o una carpeta central).
    Una fila por tipo de modelo (checkpoints, diffusion_models, vae, loras,
    text_encoders, controlnet, upscale_models...), explorador de carpetas,
    comprobacion de rutas, pestañas ingles/español, Guardar (crea .bak).
 7. Opcional: 4_Launch_Options.bat = ventana con casillas para las opciones de
    lanzamiento (--fast, --lowvram, --reserve-vram, --cache-none, --fast-disk...).
    AUTO marca las mejores para tu GPU, VRAM, RAM y discos; puedes cambiarlas a
    mano. Guardar config las aplica a run_ComfyUI.bat (se conservan al
    actualizar) y Restaurar valores vuelve a las del instalador.
 8. Opcional: 6_Extra_Tools.bat = menu con herramientas extra (español/ingles):
    1 = instalar (o actualizar) un custom node con su URL, con sus paquetes.
    2 = instalar (o actualizar) el MCP oficial de ComfyUI para controlar ComfyUI
        desde agentes de IA (Claude Code, Codex, Claude Desktop, Cursor...).
        Muestra los datos para conectar el agente. Si el agente pide una URL:
        abre run_MCP_Server.bat y usa http://127.0.0.1:8765/mcp (sin usuario ni
        clave, solo desde este PC).

 CONVERTIR / REPARAR UN COMFYUI ANTIGUO (manual con venv, o portable oficial)
  - Cierra ComfyUI y descomprime el ZIP AL LADO de tu carpeta ComfyUI:
      MiCarpeta\ComfyUI\   MiCarpeta\_tools\   MiCarpeta\5_Convert_Old_ComfyUI.bat
  - Ejecuta 5_Convert_Old_ComfyUI.bat (no el numero 1). Hacen falta 20 GB libres.
  - Modelos, nodos, inputs, outputs y workflows no se tocan.
  - Crea el Python nuevo con uv, reinstala los paquetes que tenias, instala lo
    que les falte a tus nodos, actualiza ComfyUI y prueba que arranca.
  - El Python antiguo y los .bat antiguos pasan a _old\ (borrala cuando todo
    vaya bien). Si ComfyUI no puede arrancar, vuelve el Python antiguo.

 ComfyUI-Manager (integrado en ComfyUI) funciona con la interfaz CLASICA:
 usa el boton "Manager" de la barra superior. Al lado: "Unload" (descargar
 modelos) y "Clear cache" (liberar modelos y cache de nodos).
 Para desinstalar: borra la carpeta.

FOLDER LAYOUT / ESTRUCTURA (same as the official portable / igual que el portable oficial)
 ComfyUI\          ComfyUI (git)
 python_embeded\   portable Python 3.13 (3.12 for GTX 10/older)
 update\           official update scripts / scripts oficiales
 _tools\           installer scripts, uv, portable git, uv cache, saved config
