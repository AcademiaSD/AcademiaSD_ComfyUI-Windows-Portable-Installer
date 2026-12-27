# =====================================================================
#  ComfyUI - Launch Options Editor by AcademiaSD
#  https://www.youtube.com/@Academia_SD
#
#  Choose the launch options of ComfyUI with check boxes.
#  Auto            : detects GPU / VRAM / RAM / CPU / disks and marks the best options
#  Save Config     : writes _tools\launch_config.bat (read by run_ComfyUI.bat)
#  Restore Default : back to the options of the installer
#
#  The options are checked against ComfyUI\comfy\cli_args.py of the installed
#  version: missing ones are hidden, new ones appear in the "Other" tab.
#
#  Tests without window: -SelfTest auto|default|load [-SelfSave]
#     [-FakeHw "vendor=nvidia;cc=8.6;vram=8;ram=16;nvme=0;sage=0;display=1"]
# =====================================================================
param([ValidateSet('auto', 'en', 'es')][string]$Lang = 'auto', [ValidateSet('', 'auto', 'default', 'load')][string]$SelfTest = '', [switch]$SelfSave, [string]$FakeHw = '')

$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName System.Windows.Forms, System.Drawing
[System.Windows.Forms.Application]::EnableVisualStyles()

$Base = Split-Path -Parent $PSScriptRoot   # this script lives in _tools
$Comfy = Join-Path $Base 'ComfyUI'
$Py = Join-Path $Base 'python_embeded\python.exe'
$Tools = Join-Path $Base '_tools'
$ConfigFile = Join-Path $Tools 'launch_config.bat'
$RunBat = Join-Path $Base 'run_ComfyUI.bat'
$SageDir = Join-Path $Base 'python_embeded\Lib\site-packages\sageattention'
$Utf8 = New-Object System.Text.UTF8Encoding($false)
$Inv = [Globalization.CultureInfo]::InvariantCulture

# Language: English by default; same remembered choice as the model paths editor
$LangFile = Join-Path $Tools 'model_paths_editor_lang.txt'
if ($Lang -eq 'auto') {
    $Lang = 'en'
    if (Test-Path $LangFile) { $saved = "$(Get-Content $LangFile -TotalCount 1)".Trim(); if ($saved -in @('en', 'es')) { $Lang = $saved } }
}
$Es = $Lang -eq 'es'
function T([string]$en, [string]$es) { if ($script:Es) { $es } else { $en } }

function Show-Msg([string]$Text, [string]$Icon = 'Information', [string]$Buttons = 'OK') {
    if ($SelfTest) { Write-Host "[MSG] $Text"; return 'Yes' }
    return [System.Windows.Forms.MessageBox]::Show($Text, 'Launch Options - AcademiaSD', $Buttons, $Icon)
}

if (-not (Test-Path (Join-Path $Comfy 'comfy\cli_args.py')) -or -not (Test-Path $Py)) {
    Show-Msg (T "ComfyUI is not installed in:`n$Base`n`nRun 1_Install_ComfyUI_AcademiaSD.bat first." "ComfyUI no está instalado en:`n$Base`n`nEjecuta primero 1_Install_ComfyUI_AcademiaSD.bat.") 'Error' | Out-Null
    exit 1
}

# ---------------------------------------------------------------- options
# flag | tab | kind | default value | English | Español
#   kind: -  none | num  decimal | int  integer | raw  free text (may be empty) | dir | file | choice
#   "--fast:x" = one of the values of --fast
$OptionTable = @'
--fast:fp16_accumulation|speed|-||Faster fp16 math (matrix products accumulate in fp16). Clear speed-up on RTX 30/40/50 with Flux, Wan, Qwen... with almost no visible change.|Cálculo fp16 más rápido (los productos de matrices se acumulan en fp16). Acelera claramente en RTX 30/40/50 con Flux, Wan, Qwen... casi sin cambio visible.
--fast:fp8_matrix_mult|speed|-||Computes fp8 models directly in fp8 on RTX 40/50. Faster, but it can lower image quality.|Calcula los modelos fp8 directamente en fp8 en RTX 40/50. Más rápido, pero puede bajar la calidad de imagen.
--fast:cublas_ops|speed|-||Uses cuBLAS for some fp8 operations. Experimental: gain depends on the model.|Usa cuBLAS para algunas operaciones fp8. Experimental: la mejora depende del modelo.
--fast:autotune|speed|-||cuDNN looks for the fastest convolution algorithm. Slow first run and it turns off cudaMallocAsync. Only useful if you always use the same resolution.|cuDNN busca el algoritmo de convolución más rápido. La primera ejecución es lenta y desactiva cudaMallocAsync. Solo útil si siempre usas la misma resolución.
--fast:diffusion_graphs|speed|-||Uses CUDA graphs in the diffusion model to reduce CPU work at every step. Experimental; needs cudaMallocAsync (automatic on RTX).|Usa CUDA graphs en el modelo de difusión para reducir el trabajo de la CPU en cada paso. Experimental; necesita cudaMallocAsync (automático en RTX).
--async-offload|speed|int|2|CUDA streams: moves model weights between RAM and VRAM in parallel while the GPU computes. NVIDIA and AMD already use 2 by default; more streams use more VRAM and rarely help.|Streams CUDA: mueve los pesos del modelo entre RAM y VRAM en paralelo mientras la GPU calcula. NVIDIA y AMD ya usan 2 por defecto; más streams gastan más VRAM y rara vez ayudan.
--disable-async-offload|speed|-||Turns off the CUDA streams. Try it if you get CUDA errors or black images when the model does not fit in VRAM.|Desactiva los streams CUDA. Pruébalo si tienes errores CUDA o imágenes negras cuando el modelo no cabe en la VRAM.
--cuda-malloc|speed|-||Uses the cudaMallocAsync memory allocator. Already automatic on compatible cards: only to force it.|Usa el gestor de memoria cudaMallocAsync. Ya es automático en tarjetas compatibles: solo para forzarlo.
--disable-cuda-malloc|speed|-||Turns off cudaMallocAsync. Try it if ComfyUI shows "CUDA error" at startup on old cards.|Desactiva cudaMallocAsync. Pruébalo si ComfyUI muestra "CUDA error" al arrancar en tarjetas antiguas.
--force-non-blocking|speed|-||Forces non-blocking memory transfers. It may help on some non-NVIDIA cards, but can break some workflows.|Fuerza transferencias de memoria sin espera. Puede ayudar en algunas tarjetas que no son NVIDIA, pero puede romper workflows.
--force-channels-last|speed|-||Uses the channels-last memory format. May speed up SD1.5/SDXL a little on some cards.|Usa el formato de memoria channels-last. Puede acelerar un poco SD1.5/SDXL en algunas tarjetas.
--enable-triton-backend|speed|-||comfy-kitchen uses Triton for quantized models. Needs Triton installed (2_Install_Triton_SageAttention.bat). Mainly for cards without CUDA 13.|comfy-kitchen usa Triton para los modelos cuantizados. Necesita Triton instalado (2_Install_Triton_SageAttention.bat). Sobre todo para tarjetas sin CUDA 13.
--disable-triton-backend|speed|-||Forces the Triton backend of comfy-kitchen off.|Fuerza la desactivación de Triton en comfy-kitchen.
--disable-cuda-graphs|speed|-||Turns off CUDA graphs. Only if you get errors with them.|Desactiva los CUDA graphs. Solo si te dan errores.
--disable-comfy-compiler|speed|-||Turns off the ComfyUI model compiler (and CUDA graphs). Only to solve errors.|Desactiva el compilador de modelos de ComfyUI (y los CUDA graphs). Solo para resolver errores.
--deterministic|speed|-||Uses slower algorithms that always give the same result when possible. Lowers speed.|Usa algoritmos más lentos que dan siempre el mismo resultado cuando es posible. Baja la velocidad.
--supports-fp8-compute|speed|-||Tells ComfyUI that the card can compute in fp8 even if it was not detected.|Indica a ComfyUI que la tarjeta puede calcular en fp8 aunque no lo haya detectado.
--lowvram|memory|-||For cards with little VRAM. Text encoders run on the CPU. IMPORTANT: it does nothing while Dynamic VRAM is active (default on NVIDIA), because that already manages low VRAM.|Para tarjetas con poca VRAM. Los codificadores de texto van en la CPU. IMPORTANTE: no hace nada si la VRAM dinámica está activa (por defecto en NVIDIA), porque ya gestiona la poca VRAM.
--novram|memory|-||When lowvram is not enough: keeps almost everything in RAM. Very slow, and it turns off Dynamic VRAM.|Cuando lowvram no basta: deja casi todo en la RAM. Muy lento, y desactiva la VRAM dinámica.
--highvram|memory|-||Keeps the models in VRAM after using them. Only for cards with VRAM to spare; it turns off Dynamic VRAM.|Mantiene los modelos en la VRAM después de usarlos. Solo para tarjetas con VRAM de sobra; desactiva la VRAM dinámica.
--gpu-only|memory|-||Everything stays on the GPU, text encoders included. Only for 48 GB or more; it turns off Dynamic VRAM.|Todo se queda en la GPU, incluidos los codificadores de texto. Solo para 48 GB o más; desactiva la VRAM dinámica.
--cpu|memory|-||Uses only the CPU. Very slow: only without a compatible GPU.|Usa solo la CPU. Muy lento: solo si no hay GPU compatible.
--reserve-vram|memory|num|1.0|GB of VRAM kept free for Windows and other programs (browser, OBS...). By default ComfyUI reserves about 0.6-0.7 GB. Raise it if the PC stutters or you get out of memory errors.|GB de VRAM que se dejan libres para Windows y otros programas (navegador, OBS...). Por defecto ComfyUI reserva unos 0,6-0,7 GB. Súbelo si el PC va a tirones o tienes errores de memoria.
--vram-headroom|memory|num|0.5|Extra GB that Dynamic VRAM always tries to keep free, also counting the VRAM used by other programs.|GB extra que la VRAM dinámica intenta mantener siempre libres, contando también la VRAM que usan otros programas.
--fast-disk|memory|-||Reads the models directly from disk instead of filling the RAM. ComfyUI already does it by itself on the disks it detects as fast; this forces it on all of them. Only with fast NVMe SSDs.|Lee los modelos directamente del disco en vez de llenar la RAM. ComfyUI ya lo hace solo en los discos que detecta como rápidos; esto lo fuerza en todos. Solo con SSD NVMe rápidos.
--disable-fast-disk|memory|-||Never uses the disk as an extension of the RAM. For slow disks or to reduce disk reads.|No usa nunca el disco como ampliación de la RAM. Para discos lentos o para reducir lecturas.
--disable-dynamic-vram|memory|-||Goes back to the old model loading based on estimates. Only if Dynamic VRAM gives you problems.|Vuelve a la carga de modelos antigua basada en estimaciones. Solo si la VRAM dinámica te da problemas.
--enable-dynamic-vram|memory|-||Forces Dynamic VRAM on systems where it is not on by default.|Fuerza la VRAM dinámica en equipos donde no viene activada.
--disable-smart-memory|memory|-||Moves models to RAM as soon as they are used, instead of keeping them in VRAM. Uses less VRAM, slower.|Pasa los modelos a la RAM en cuanto se usan, en vez de mantenerlos en la VRAM. Gasta menos VRAM, más lento.
--disable-pinned-memory|memory|-||Does not use pinned RAM. Frees RAM in PCs with little memory, but loading into the GPU is slower.|No usa RAM fijada (pinned). Libera RAM en equipos con poca memoria, pero la carga a la GPU es más lenta.
--disable-nvml-pressure|memory|-||Dynamic VRAM asks CUDA instead of NVML for the free memory. Only to solve problems.|La VRAM dinámica consulta la memoria libre a CUDA en vez de a NVML. Solo para resolver problemas.
--mmap-torch-files|memory|-||Uses mmap to load .ckpt/.pt files: less RAM when loading.|Usa mmap al cargar archivos .ckpt/.pt: menos RAM durante la carga.
--disable-mmap|memory|-||Does not use mmap for safetensors. Can help with models on network drives; uses more RAM.|No usa mmap con los safetensors. Puede ayudar con modelos en unidades de red; gasta más RAM.
--cache-none|cache|-||Keeps no results between nodes. Uses the least RAM/VRAM, but every run executes the whole workflow again. Useful with 16 GB of RAM or less.|No guarda resultados entre nodos. Es lo que menos RAM/VRAM gasta, pero cada ejecución repite todo el workflow. Útil con 16 GB de RAM o menos.
--cache-ram|cache|raw||Default mode: frees the cache when RAM runs low. Optional: GB to keep free (for example 8), or two values: active and inactive (8 64).|Modo por defecto: libera la caché cuando falta RAM. Opcional: GB que se dejan libres (por ejemplo 8), o dos valores: activa e inactiva (8 64).
--cache-lru|cache|int|10|Keeps the results of the last N nodes. Good when you jump between several workflows; may use more RAM/VRAM.|Guarda los resultados de los últimos N nodos. Bueno si alternas entre varios workflows; puede gastar más RAM/VRAM.
--cache-classic|cache|-||Old cache: keeps everything from the last workflow without watching the free RAM.|Caché antigua: guarda todo lo del último workflow sin vigilar la RAM libre.
--high-ram|cache|-||For PCs with a lot of RAM: classic cache and no limit when keeping models in RAM. With little RAM it fills the page file.|Para equipos con muchísima RAM: caché clásica y sin límite al guardar modelos en RAM. Con poca RAM llena el archivo de paginación.
--force-output-rerun|cache|-||Runs the output nodes (save image/video) again even if nothing changed.|Vuelve a ejecutar los nodos de salida (guardar imagen/vídeo) aunque nada haya cambiado.
--use-sage-attention|attention|-||SageAttention: the fastest attention for video and image on RTX. Needs 2_Install_Triton_SageAttention.bat.|SageAttention: la atención más rápida para vídeo e imagen en RTX. Necesita 2_Install_Triton_SageAttention.bat.
--use-pytorch-cross-attention|attention|-||PyTorch attention (SDPA). It is the normal choice, stable and fast.|Atención de PyTorch (SDPA). Es la opción normal, estable y rápida.
--use-flash-attention|attention|-||FlashAttention. You have to install the flash-attn package yourself; if it is missing ComfyUI does not start.|FlashAttention. Tienes que instalar tú el paquete flash-attn; si falta, ComfyUI no arranca.
--use-ck-attention|attention|-||Comfy Kitchen attention. New and experimental.|Atención de Comfy Kitchen. Nueva y experimental.
--use-split-cross-attention|attention|-||Splits attention into parts: less VRAM, slower. For old cards.|Divide la atención en partes: menos VRAM, más lento. Para tarjetas antiguas.
--use-quad-cross-attention|attention|-||Sub-quadratic attention: less VRAM, slower. For old cards.|Atención sub-cuadrática: menos VRAM, más lento. Para tarjetas antiguas.
--disable-xformers|attention|-||Ignores xformers even if it is installed.|Ignora xformers aunque esté instalado.
--force-upcast-attention|attention|-||Computes attention with more precision. Try it if you get black images.|Calcula la atención con más precisión. Pruébalo si salen imágenes negras.
--dont-upcast-attention|attention|-||Never raises the precision of attention. Only for tests.|No sube nunca la precisión de la atención. Solo para pruebas.
--force-fp32|precision|-||Everything in fp32: maximum precision, double memory and slower. For cards with fp16 problems.|Todo en fp32: máxima precisión, doble de memoria y más lento. Para tarjetas con problemas en fp16.
--force-fp16|precision|-||Forces everything to fp16.|Fuerza todo a fp16.
--fp32-unet|precision|-||Diffusion model in fp32.|Modelo de difusión en fp32.
--fp64-unet|precision|-||Diffusion model in fp64 (extremely slow).|Modelo de difusión en fp64 (lentísimo).
--bf16-unet|precision|-||Diffusion model in bf16.|Modelo de difusión en bf16.
--fp16-unet|precision|-||Diffusion model in fp16.|Modelo de difusión en fp16.
--fp8_e4m3fn-unet|precision|-||Stores the diffusion model in fp8 (e4m3fn): half the memory, some quality loss.|Guarda el modelo de difusión en fp8 (e4m3fn): la mitad de memoria, algo menos de calidad.
--fp8_e5m2-unet|precision|-||Stores the diffusion model in fp8 (e5m2).|Guarda el modelo de difusión en fp8 (e5m2).
--fp8_e8m0fnu-unet|precision|-||Stores the diffusion model in fp8 (e8m0fnu). Only for tests.|Guarda el modelo de difusión en fp8 (e8m0fnu). Solo para pruebas.
--fp16-vae|precision|-||VAE in fp16: less VRAM, but may give black images.|VAE en fp16: menos VRAM, pero puede dar imágenes negras.
--fp32-vae|precision|-||VAE in fp32: avoids black images, uses more VRAM.|VAE en fp32: evita imágenes negras, gasta más VRAM.
--bf16-vae|precision|-||VAE in bf16.|VAE en bf16.
--cpu-vae|precision|-||Runs the VAE on the CPU. Saves VRAM in the last step, but very slow.|Ejecuta el VAE en la CPU. Ahorra VRAM en el último paso, pero es muy lento.
--fp8_e4m3fn-text-enc|precision|-||Text encoder in fp8 (e4m3fn): less memory.|Codificador de texto en fp8 (e4m3fn): menos memoria.
--fp8_e5m2-text-enc|precision|-||Text encoder in fp8 (e5m2): less memory.|Codificador de texto en fp8 (e5m2): menos memoria.
--fp16-text-enc|precision|-||Text encoder in fp16.|Codificador de texto en fp16.
--fp32-text-enc|precision|-||Text encoder in fp32: more precision, more memory.|Codificador de texto en fp32: más precisión, más memoria.
--bf16-text-enc|precision|-||Text encoder in bf16.|Codificador de texto en bf16.
--fp16-intermediates|precision|-||Experimental: data passed between nodes in fp16. Saves RAM in long videos.|Experimental: los datos entre nodos van en fp16. Ahorra RAM en vídeos largos.
--windows-standalone-build|interface|-||Portable mode: opens the browser on start and turns on the assets system. Recommended.|Modo portable: abre el navegador al arrancar y activa el sistema de assets. Recomendado.
--enable-manager-legacy-ui|interface|-||ComfyUI-Manager with the CLASSIC interface. Recommended.|ComfyUI-Manager con la interfaz CLÁSICA. Recomendado.
--enable-manager|interface|-||ComfyUI-Manager with the new interface (not needed with the classic one).|ComfyUI-Manager con la interfaz nueva (no hace falta con la clásica).
--disable-manager-ui|interface|-||Hides the Manager interface; its background tasks keep working.|Oculta la interfaz del Manager; sus tareas en segundo plano siguen funcionando.
--enable-agent|interface|-||Turns on the ComfyUI agent feature.|Activa la función de agente de ComfyUI.
--preview-method|interface|choice|auto|Preview while generating: auto, latent2rgb (fast) or taesd (better quality, needs the vae_approx models).|Vista previa mientras genera: auto, latent2rgb (rápida) o taesd (mejor calidad, necesita los modelos vae_approx).
--preview-size|interface|int|512|Maximum size of the preview in pixels.|Tamaño máximo de la vista previa en píxeles.
--auto-launch|interface|-||Opens the browser when ComfyUI starts.|Abre el navegador cuando arranca ComfyUI.
--disable-auto-launch|interface|-||Does not open the browser on start.|No abre el navegador al arrancar.
--disable-metadata|interface|-||Does not save the workflow or the prompt inside the images.|No guarda el workflow ni el prompt dentro de las imágenes.
--multi-user|interface|-||Separate settings and workflows for each user.|Ajustes y workflows separados para cada usuario.
--disable-all-custom-nodes|interface|-||Starts without custom nodes. Useful to find which one is failing (it also removes the Manager buttons of the top bar).|Arranca sin nodos personalizados. Útil para saber cuál falla (también quita los botones del Manager de la barra superior).
--whitelist-custom-nodes|interface|raw||Folders of the custom nodes to load even with the option above (separated by spaces).|Carpetas de los nodos que se cargan aunque uses la opción anterior (separadas por espacios).
--disabled-nodes-config|interface|file||YAML file with the list of nodes to disable.|Archivo YAML con la lista de nodos a desactivar.
--disable-partner-nodes|interface|-||Removes the paid API nodes.|Quita los nodos de API de pago.
--offline|interface|-||The interface does not connect to the internet; also removes the paid API nodes.|La interfaz no se conecta a internet; también quita los nodos de API de pago.
--disable-api-nodes|interface|-||Old name of --offline.|Nombre antiguo de --offline.
--disable-product-tips|interface|-||Hides the product tips in the console.|Oculta los avisos de productos en la consola.
--listen|network|raw|0.0.0.0|Allows access from other devices (phone, another PC). 0.0.0.0 = your whole network. Anyone on that network can use your ComfyUI.|Permite entrar desde otros dispositivos (móvil, otro PC). 0.0.0.0 = toda tu red. Cualquiera en esa red podrá usar tu ComfyUI.
--port|network|int|8188|Port of the web page. Change it to run two ComfyUI at the same time.|Puerto de la página web. Cámbialo para tener dos ComfyUI a la vez.
--cuda-device|network|raw|0|Number of the NVIDIA GPU to use if you have several (0, 1, or 0,1).|Número de la GPU NVIDIA a usar si tienes varias (0, 1, o 0,1).
--default-device|network|int|0|Main GPU; the others stay visible.|GPU principal; las demás siguen visibles.
--oneapi-device-selector|network|raw||Intel GPU to use (oneAPI selector).|GPU Intel a usar (selector oneAPI).
--max-upload-size|network|num|100|Maximum size of uploaded files in MB. Raise it for long videos.|Tamaño máximo de los archivos subidos, en MB. Súbelo para vídeos largos.
--enable-cors-header|network|raw||Allows other web pages to use this ComfyUI (CORS). Empty = any page.|Permite que otras páginas web usen este ComfyUI (CORS). Vacío = cualquiera.
--tls-keyfile|network|file||TLS key to use https (needs the certificate too).|Clave TLS para usar https (necesita también el certificado).
--tls-certfile|network|file||TLS certificate to use https (needs the key too).|Certificado TLS para usar https (necesita también la clave).
--enable-compress-response-body|network|-||Compresses the answers of the server. Useful through a slow connection.|Comprime las respuestas del servidor. Útil con conexiones lentas.
--output-directory|folders|dir||Folder where images and videos are saved.|Carpeta donde se guardan imágenes y vídeos.
--input-directory|folders|dir||Folder of the input images.|Carpeta de las imágenes de entrada.
--temp-directory|folders|dir||Folder for temporary files.|Carpeta de archivos temporales.
--previews-directory|folders|dir||Folder for the generated previews.|Carpeta para las vistas previas generadas.
--user-directory|folders|dir||User folder (settings and workflows). It must exist.|Carpeta de usuario (ajustes y workflows). Debe existir.
--models-directory|folders|dir||Replaces the ComfyUI models folder. To add folders use 3_Edit_Model_Paths.bat instead.|Sustituye la carpeta models de ComfyUI. Para añadir carpetas usa mejor 3_Edit_Model_Paths.bat.
--base-directory|folders|dir||Base folder for models, custom_nodes, input, output, temp and user.|Carpeta base de models, custom_nodes, input, output, temp y user.
--extra-model-paths-config|folders|file||Additional extra_model_paths.yaml file.|Archivo extra_model_paths.yaml adicional.
--database-url|folders|raw||Address of the ComfyUI database.|Dirección de la base de datos de ComfyUI.
--max-concurrent-workflows|other|int|1|How many workflows can run at the same time. 1 = one after another (normal). More needs a lot more VRAM and RAM.|Cuántos workflows pueden ejecutarse a la vez. 1 = uno detrás de otro (normal). Más necesita mucha más VRAM y RAM.
--default-hashing-function|other|choice|sha256|Function used to compare duplicated files.|Función usada para comparar archivos duplicados.
--enable-assets|other|-||Turns on the assets system (library of files).|Activa el sistema de assets (biblioteca de archivos).
--disable-assets|other|-||Turns off the assets system. Can shorten the startup with many files.|Desactiva el sistema de assets. Puede acortar el arranque si tienes muchos archivos.
--enable-asset-hashing|other|-||Computes the hash of all the assets. Slow with large model folders.|Calcula el hash de todos los assets. Lento con carpetas de modelos grandes.
--verbose|other|raw|INFO|Level of detail in the console: DEBUG, DETAIL, INFO, WARNING, ERROR or CRITICAL.|Nivel de detalle en la consola: DEBUG, DETAIL, INFO, WARNING, ERROR o CRITICAL.
--log-stdout|other|-||Sends the messages to the standard output.|Envía los mensajes a la salida estándar.
--dont-print-server|other|-||Does not show the server messages.|No muestra los mensajes del servidor.
--front-end-version|other|raw||Version of the web interface, for example Comfy-Org/ComfyUI_frontend@latest.|Versión de la interfaz web, por ejemplo Comfy-Org/ComfyUI_frontend@latest.
--front-end-root|other|dir||Folder with your own web interface.|Carpeta con una interfaz web propia.
--comfy-api-base|other|raw||Address of the ComfyUI API.|Dirección de la API de ComfyUI.
--feature-flag|other|raw||Turns on a server feature: KEY or KEY=VALUE.|Activa una función del servidor: CLAVE o CLAVE=VALOR.
--debug-hang|other|-||Shows where ComfyUI is stuck when you press Ctrl-C.|Muestra dónde está bloqueado ComfyUI al pulsar Ctrl-C.
--assert-graph-breaks|other|-||For developers: stops on compiler graph breaks.|Para desarrolladores: se detiene si el compilador corta el grafo.
'@

# these make ComfyUI exit right after starting: never offered
$Hidden = @('--quick-test-for-ci', '--list-feature-flags', '--help', '-h')
# pairs that cancel each other but are not declared as exclusive in cli_args.py
$ExtraGroups = @(
    @('--async-offload', '--disable-async-offload'), @('--fast-disk', '--disable-fast-disk'),
    @('--enable-dynamic-vram', '--disable-dynamic-vram'), @('--enable-triton-backend', '--disable-triton-backend'),
    @('--enable-assets', '--disable-assets'), @('--auto-launch', '--disable-auto-launch'),
    @('--force-fp32', '--fp32-unet', '--fp64-unet', '--bf16-unet', '--fp16-unet', '--fp8_e4m3fn-unet', '--fp8_e5m2-unet', '--fp8_e8m0fnu-unet')
)
# tabs whose options are decided by the Auto button (the rest is never touched by it)
$AutoTabs = @('speed', 'memory', 'cache', 'attention', 'precision')

function Get-TabTitle([string]$Tab) {
    switch ($Tab) {
        'main' { T 'Main' 'Principales' }
        'speed' { T 'Speed' 'Velocidad' }
        'memory' { T 'VRAM / RAM' 'VRAM / RAM' }
        'cache' { T 'Cache' 'Caché' }
        'attention' { T 'Attention' 'Atención' }
        'precision' { T 'Precision' 'Precisión' }
        'interface' { T 'Interface / Nodes' 'Interfaz / Nodos' }
        'network' { T 'Network / GPU' 'Red / GPU' }
        'folders' { T 'Folders' 'Carpetas' }
        default { T 'Other' 'Otros' }
    }
}
$Tabs = @('main', 'speed', 'memory', 'cache', 'attention', 'precision', 'interface', 'network', 'folders', 'other')

# ---------------------------------------------------------------- talk to ComfyUI's own argument parser
# The code goes through stdin (PS 5.1 breaks quotes in -c) and must be ASCII.
$PyParser = @'
import sys, json
sys.path.insert(0, sys.argv[1])
sys.argv = [sys.argv[0]] + sys.argv[2:]
from comfy.cli_args import parser
if len(sys.argv) > 1:
    def fail(message):
        print(json.dumps({"error": str(message)})); sys.exit(0)
    parser.error = fail
    with open(sys.argv[1], encoding="utf-8") as f:
        parser.parse_args(json.load(f))
    print(json.dumps({"error": ""}))
else:
    options = []
    for a in parser._actions:
        if a.option_strings:
            choices = [str(getattr(c, "value", c)) for c in (a.choices or [])]
            options.append({"flag": a.option_strings[-1], "value": a.nargs != 0, "choices": choices, "help": (a.help or "").replace("%%", "%")})
    fast = []
    try:
        from comfy.cli_args import PerformanceFeature
        fast = [p.value for p in PerformanceFeature]
    except ImportError:
        pass
    groups = [[a.option_strings[-1] for a in g._group_actions] for g in parser._mutually_exclusive_groups]
    print(json.dumps({"options": options, "groups": groups, "fast": fast}))
'@

function Invoke-PyJson([string]$Code, [string[]]$Arguments) {
    $old = $ErrorActionPreference; $ErrorActionPreference = 'Continue'
    try { $out = $Code | & $Py -s - @Arguments 2>$null } finally { $ErrorActionPreference = $old }
    $line = @($out | Where-Object { "$_".StartsWith('{') }) | Select-Object -Last 1
    if (-not $line) { throw (T 'Could not read the options of ComfyUI (comfy\cli_args.py).' 'No se pudieron leer las opciones de ComfyUI (comfy\cli_args.py).') }
    return $line | ConvertFrom-Json
}

$Cli = Invoke-PyJson $PyParser @($Comfy)
$CliByFlag = @{}
foreach ($o in $Cli.options) { $CliByFlag[$o.flag] = $o }

$Options = [ordered]@{}
foreach ($line in ($OptionTable -split "`r?`n")) {
    if (-not $line.Trim()) { continue }
    $f = $line.Split('|')
    $id = $f[0]
    if ($id -like '--fast:*') { if ($Cli.fast -notcontains $id.Substring(7)) { continue } }
    elseif (-not $CliByFlag.ContainsKey($id)) { continue }
    $Options[$id] = [pscustomobject]@{ Id = $id; Tab = $f[1]; Kind = $f[2]; Default = $f[3]; En = $f[4]; Es = $f[5] }
}
# options of newer ComfyUI versions that are not in the table
foreach ($v in $Cli.fast) { if (-not $Options.Contains("--fast:$v")) { $Options["--fast:$v"] = [pscustomobject]@{ Id = "--fast:$v"; Tab = 'speed'; Kind = '-'; Default = ''; En = "--fast $v"; Es = "--fast $v" } } }
foreach ($o in $Cli.options) {
    if ($o.flag -eq '--fast' -or $Hidden -contains $o.flag -or $Options.Contains($o.flag)) { continue }
    $kind = if (-not $o.value) { '-' } elseif (@($o.choices).Count) { 'choice' } else { 'raw' }
    $h = ("$($o.help)" -replace '\s+', ' ').Trim()
    $def = if ($kind -eq 'choice') { @($o.choices)[0] } else { '' }
    $Options[$o.flag] = [pscustomobject]@{ Id = $o.flag; Tab = 'other'; Kind = $kind; Default = $def; En = $h; Es = $h }
}
# First tab: the usual options and everything the Auto button can mark, together in one place
$MainIds = @('--fast:fp16_accumulation', '--use-sage-attention', '--async-offload', '--reserve-vram', '--lowvram', '--fast-disk', '--cache-none', '--high-ram', '--cpu', '--windows-standalone-build', '--enable-manager-legacy-ui')
$AutoIds = @($Options.Values | Where-Object { $AutoTabs -contains $_.Tab } | ForEach-Object { $_.Id })
foreach ($id in $MainIds) { if ($Options.Contains($id)) { $Options[$id].Tab = 'main' } }
$Groups = @()
foreach ($g in $Cli.groups) { $Groups += , @($g) }
foreach ($g in $ExtraGroups) { $Groups += , $g }

# ---------------------------------------------------------------- state: $State[id] = @{ On; Value }   $Extra = free text
$State = @{}
$Extra = ''
function Reset-State {
    foreach ($o in $Options.Values) { $script:State[$o.Id] = @{ On = $false; Value = $o.Default } }
    $script:Extra = ''
}
function Set-Option([string]$Id, $Value = $null) {
    if (-not $State.ContainsKey($Id)) { return $false }
    foreach ($g in $Groups) { if ($g -contains $Id) { foreach ($x in $g) { if ($x -ne $Id -and $State.ContainsKey($x)) { $State[$x].On = $false } } } }
    $State[$Id].On = $true
    if ($null -ne $Value) { $State[$Id].Value = "$Value" }
    return $true
}

function Get-Profile {
    try { return Get-Content (Join-Path $Tools 'profile.json') -Raw | ConvertFrom-Json } catch { return $null }
}

function Set-DefaultState {
    Reset-State
    [void](Set-Option '--windows-standalone-build')
    [void](Set-Option '--enable-manager-legacy-ui')
    if ($Hw.Vendor -eq 'cpu') { [void](Set-Option '--cpu') }
    if ($Hw.Sage) { [void](Set-Option '--use-sage-attention') }
}

function Split-Args([string]$Text) { return @([regex]::Matches($Text, '(?:"[^"]*"|[^\s"])+') | ForEach-Object { $_.Value }) }

function ConvertTo-ArgLine {
    $parts = New-Object System.Collections.ArrayList
    $fast = @()
    foreach ($o in $Options.Values) {
        $s = $State[$o.Id]
        if (-not $s.On) { continue }
        if ($o.Id -like '--fast:*') { $fast += $o.Id.Substring(7); continue }
        $v = "$($s.Value)".Trim()
        if ($o.Kind -eq '-') { [void]$parts.Add($o.Id); continue }
        if ($o.Kind -in 'dir', 'file') {
            $v = $v.Trim('"')
            if ($v.Length -gt 3) { $v = $v.TrimEnd('\') }
            if ($v -match '\s') { $v = "`"$v`"" }
        }
        [void]$parts.Add(("$($o.Id) $v").Trim())
    }
    if ($fast.Count) { [void]$parts.Add("--fast $($fast -join ' ')") }
    if ($Extra.Trim()) { [void]$parts.Add($Extra.Trim()) }
    return ($parts -join ' ')
}

function Import-ArgLine([string]$Text) {
    Reset-State
    $rest = @()
    $tok = Split-Args $Text
    $i = 0
    while ($i -lt $tok.Count) {
        $flag = $tok[$i]; $i++
        $vals = @()
        while ($i -lt $tok.Count -and -not $tok[$i].StartsWith('--')) { $vals += $tok[$i]; $i++ }
        if ($flag -eq '--fast') {
            $names = if ($vals.Count) { $vals } else { @($Cli.fast) }
            foreach ($n in $names) { if (-not (Set-Option "--fast:$n")) { $rest += "--fast $n" } }
        } elseif ($State.ContainsKey($flag) -and -not $State[$flag].On -and -not ($Options[$flag].Kind -eq '-' -and $vals.Count)) {
            $v = $vals -join ' '
            if ($Options[$flag].Kind -in 'dir', 'file') { $v = $v.Trim('"') }
            if ($Options[$flag].Kind -eq '-') { [void](Set-Option $flag) } else { [void](Set-Option $flag $v) }
        } else { $rest += (@($flag) + $vals) -join ' ' }
    }
    $script:Extra = $rest -join ' '
}

# ---------------------------------------------------------------- hardware
function Get-DiskInfo {
    # all the drives where models are read from + the temp drive
    $paths = @((Join-Path $Comfy 'models'), [IO.Path]::GetTempPath())
    $yaml = Join-Path $Comfy 'extra_model_paths.yaml'
    if (Test-Path $yaml) { foreach ($m in [regex]::Matches((Get-Content $yaml -Raw -Encoding UTF8), "(?m)^[^#\r\n]*?[\s'`"]([A-Za-z]:[\\/])")) { $paths += $m.Groups[1].Value } }
    $letters = @($paths | ForEach-Object { "$([IO.Path]::GetPathRoot($_))".Substring(0, 1).ToUpper() } | Select-Object -Unique)
    $known = $true; $nvme = $true; $text = @()
    foreach ($l in $letters) {
        try {
            $n = (Get-Partition -DriveLetter $l -ErrorAction Stop).DiskNumber
            $d = Get-PhysicalDisk -ErrorAction Stop | Where-Object { "$($_.DeviceId)" -eq "$n" } | Select-Object -First 1
            if (-not $d) { throw 'no disk' }
            $type = if ("$($d.BusType)" -eq 'NVMe') { 'NVMe' } elseif ("$($d.MediaType)" -in 'SSD', 'HDD') { "$($d.MediaType) $($d.BusType)" } else { "$($d.BusType)" }
            if ("$($d.BusType)" -ne 'NVMe') { $nvme = $false }
            $text += "${l}: $type"
        } catch { $known = $false; $nvme = $false; $text += "${l}: ?" }
    }
    return [pscustomobject]@{ AllNvme = $nvme; Known = $known; Text = ($text -join ', ') }
}

function Get-Hardware {
    $h = [pscustomobject]@{ Vendor = 'cpu'; Gpu = ''; CC = 0.0; Vram = 0.0; Display = $false; Cpu = ''; Cores = 0; Ram = 0.0; AllNvme = $false; DiskKnown = $false; Disk = ''; Sage = (Test-Path $SageDir) }
    $prof = Get-Profile
    $ctl = @()
    try { $ctl = @(Get-CimInstance Win32_VideoController -ErrorAction Stop | ForEach-Object { $_.Name }) } catch {}

    $smi = Get-Command nvidia-smi -ErrorAction SilentlyContinue
    $smiPath = if ($smi) { $smi.Source } else { Join-Path $env:SystemRoot 'System32\nvidia-smi.exe' }
    $nv = $null
    if (Test-Path $smiPath) {
        $old = $ErrorActionPreference; $ErrorActionPreference = 'Continue'
        try { $lines = & $smiPath --query-gpu=name,memory.total,compute_cap,display_active --format=csv,noheader,nounits 2>$null } finally { $ErrorActionPreference = $old }
        foreach ($l in @($lines)) {
            $p = "$l" -split ',\s*'
            if ($p.Count -lt 4) { continue }
            $mem = 0.0; $cc = 0.0
            if (-not [double]::TryParse($p[1], [Globalization.NumberStyles]::Float, $Inv, [ref]$mem)) { continue }
            [void][double]::TryParse($p[2], [Globalization.NumberStyles]::Float, $Inv, [ref]$cc)
            $c = [pscustomobject]@{ Name = $p[0].Trim(); Vram = $mem / 1024; CC = $cc; Display = ($p[3].Trim() -eq 'Enabled') }
            if (-not $nv -or $c.CC -gt $nv.CC -or ($c.CC -eq $nv.CC -and $c.Vram -gt $nv.Vram)) { $nv = $c }
        }
    }

    # what counts is the PyTorch that was installed (profile.json)
    if ($prof -and $prof.Vendor) { $h.Vendor = "$($prof.Vendor)" }
    elseif ($nv) { $h.Vendor = 'nvidia' }
    elseif ($ctl -match 'Radeon|AMD') { $h.Vendor = 'amd' }
    elseif ($ctl -match 'Arc') { $h.Vendor = 'intel' }

    if ($h.Vendor -like 'nvidia*' -and $nv) { $h.Gpu = $nv.Name; $h.CC = $nv.CC; $h.Vram = $nv.Vram; $h.Display = $nv.Display }
    else {
        $rx = switch ($h.Vendor) { 'amd' { 'Radeon|AMD' } 'intel' { 'Intel' } 'cpu' { '.' } default { 'NVIDIA' } }
        $h.Display = $true
        foreach ($k in @(Get-ItemProperty 'HKLM:\SYSTEM\CurrentControlSet\Control\Class\{4d36e968-e325-11ce-bfc1-08002be10318}\0*' -ErrorAction SilentlyContinue)) {
            if ("$($k.DriverDesc)" -notmatch $rx) { continue }
            $q = $k.'HardwareInformation.qwMemorySize'
            $gb = if ($q -is [long] -or $q -is [uint64] -or $q -is [int]) { [double]$q / 1GB } else { 0.0 }
            if (-not $h.Gpu -or $gb -gt $h.Vram) { $h.Gpu = "$($k.DriverDesc)"; $h.Vram = $gb }
        }
    }
    try { $c = Get-CimInstance Win32_Processor -ErrorAction Stop | Select-Object -First 1; $h.Cpu = "$($c.Name)".Trim(); $h.Cores = $c.NumberOfCores } catch {}
    try { $h.Ram = (Get-CimInstance Win32_ComputerSystem -ErrorAction Stop).TotalPhysicalMemory / 1GB } catch {}
    $d = Get-DiskInfo
    $h.AllNvme = $d.AllNvme; $h.DiskKnown = $d.Known; $h.Disk = $d.Text

    if ($FakeHw) {
        foreach ($kv in $FakeHw.Split(';')) {
            $k, $v = $kv.Split('=')
            switch ($k) {
                'vendor' { $h.Vendor = $v } 'cc' { $h.CC = [double]::Parse($v, $Inv) } 'vram' { $h.Vram = [double]::Parse($v, $Inv) }
                'ram' { $h.Ram = [double]::Parse($v, $Inv) } 'nvme' { $h.AllNvme = $v -eq '1'; $h.DiskKnown = $true } 'sage' { $h.Sage = $v -eq '1' } 'display' { $h.Display = $v -eq '1' }
            }
        }
        $h.Gpu = "TEST $($h.Vendor)"
    }
    return $h
}

# Marks the best options for this PC. Returns the explanation of every decision.
function Set-AutoState {
    foreach ($o in $Options.Values) { if ($AutoIds -contains $o.Id) { $State[$o.Id].On = $false; $State[$o.Id].Value = $o.Default } }
    $yes = New-Object System.Collections.ArrayList
    $no = New-Object System.Collections.ArrayList
    $isNv = $Hw.Vendor -like 'nvidia*'
    $vram = [math]::Round($Hw.Vram, 1); $ram = [math]::Round($Hw.Ram)

    if ($Hw.Vendor -eq 'cpu') {
        if (Set-Option '--cpu') { [void]$yes.Add((T "--cpu: no compatible GPU, everything runs on the $($Hw.Cpu)." "--cpu: no hay GPU compatible, todo se ejecuta en el $($Hw.Cpu).")) }
    }

    # speed
    if ($isNv -and $Hw.CC -ge 8.0) {
        if (Set-Option '--fast:fp16_accumulation') { [void]$yes.Add((T '--fast fp16_accumulation: RTX 30 or newer, faster with almost no visible change.' '--fast fp16_accumulation: RTX 30 o superior, más rápido casi sin cambio visible.')) }
    }
    if ($isNv -and $Hw.CC -ge 7.5) {
        if ($Hw.Sage) { if (Set-Option '--use-sage-attention') { [void]$yes.Add((T '--use-sage-attention: SageAttention is installed.' '--use-sage-attention: SageAttention está instalado.')) } }
        else { [void]$no.Add((T 'SageAttention is not installed: run 2_Install_Triton_SageAttention.bat and press Auto again to gain speed.' 'SageAttention no está instalado: ejecuta 2_Install_Triton_SageAttention.bat y pulsa Auto otra vez para ganar velocidad.')) }
    }
    if ($isNv -or $Hw.Vendor -eq 'amd') { [void]$no.Add((T 'CUDA streams (--async-offload): not needed, 2 streams are already the default.' 'Streams CUDA (--async-offload): no hace falta, ya usa 2 streams por defecto.')) }

    # VRAM
    if ($isNv) { [void]$no.Add((T '--lowvram: not needed, on NVIDIA Dynamic VRAM already handles it (the option does nothing).' '--lowvram: no hace falta, en NVIDIA la VRAM dinámica ya se encarga (la opción no hace nada).')) }
    elseif ($Hw.Vendor -ne 'cpu' -and $Hw.Vram -gt 0 -and $Hw.Vram -le 8.5) {
        if (Set-Option '--lowvram') { [void]$yes.Add((T "--lowvram: only $vram GB of VRAM." "--lowvram: solo $vram GB de VRAM.")) }
    }
    if ($Hw.Vendor -ne 'cpu' -and $Hw.Display -and $Hw.Vram -ge 15) {
        if (Set-Option '--reserve-vram' '1.0') { [void]$yes.Add((T "--reserve-vram 1.0: with $vram GB there is room to leave 1 GB for Windows and the browser (the monitor uses this GPU)." "--reserve-vram 1.0: con $vram GB sobra para dejar 1 GB a Windows y el navegador (el monitor usa esta GPU).")) }
    } elseif ($Hw.Vendor -ne 'cpu') {
        [void]$no.Add((T '--reserve-vram: left automatic so no VRAM is wasted (about 0.6 GB).' '--reserve-vram: en automático para no desperdiciar VRAM (unos 0,6 GB).'))
    }

    # RAM and disk
    if ($Hw.Ram -gt 0 -and $Hw.Ram -le 16.5) {
        if (Set-Option '--cache-none') { [void]$yes.Add((T "--cache-none: only $ram GB of RAM. Each run repeats the whole workflow; unmark it if you prefer speed." "--cache-none: solo $ram GB de RAM. Cada ejecución repite todo el workflow; desmárcala si prefieres velocidad.")) }
    } elseif ($Hw.Ram -ge 120) {
        if (Set-Option '--high-ram') { [void]$yes.Add((T "--high-ram: $ram GB of RAM, models stay in memory." "--high-ram: $ram GB de RAM, los modelos se quedan en memoria.")) }
    } else { [void]$no.Add((T "Cache: automatic, it adapts to your $ram GB of RAM." "Caché: automática, se adapta a tus $ram GB de RAM.")) }
    if ($isNv) { [void]$no.Add((T '--fast-disk: not needed, ComfyUI already detects by itself which disks are fast.' '--fast-disk: no hace falta, ComfyUI ya detecta solo qué discos son rápidos.')) }
    return [pscustomobject]@{ Yes = $yes; No = $no }
}

# ---------------------------------------------------------------- load / save
function Import-Config {
    Set-DefaultState
    if (-not (Test-Path $ConfigFile)) { return $false }
    $m = [regex]::Match([IO.File]::ReadAllText($ConfigFile, $Utf8), '(?m)^set "COMFY_ARGS=(.*)"\r?$')
    if (-not $m.Success) { return $false }
    Import-ArgLine $m.Groups[1].Value.Trim()
    return $true
}

function Test-ArgLine([string]$Line) {
    if ($Line -match '[&|<>^%!]') { return (T 'The characters & | < > ^ % ! cannot be used.' 'No se pueden usar los caracteres & | < > ^ % !') }
    if (([regex]::Matches($Line, '"')).Count % 2) { return (T 'There is an unclosed quote (").' 'Hay una comilla (") sin cerrar.') }
    foreach ($o in $Options.Values) {
        if ($State[$o.Id].On -and $o.Kind -in 'dir', 'file' -and -not "$($State[$o.Id].Value)".Trim()) { return "$($o.Id): $(T 'choose a path' 'elige una ruta')" }
    }
    $tokens = @(Split-Args $Line | ForEach-Object { $_.Replace('"', '') })
    foreach ($h in $Hidden) { if ($tokens -contains $h) { return "$h $(T 'would close ComfyUI right after starting.' 'cerraría ComfyUI nada más arrancar.')" } }
    $tmp = Join-Path ([IO.Path]::GetTempPath()) "comfy_launch_$PID.json"
    try {
        [IO.File]::WriteAllText($tmp, (ConvertTo-Json -InputObject ([string[]]$tokens) -Compress), $Utf8)
        return "$((Invoke-PyJson $PyParser @($Comfy, $tmp)).error)"
    } finally { Remove-Item -LiteralPath $tmp -Force -ErrorAction SilentlyContinue }
}

# run_ComfyUI.bat of older installers does not read the saved config: add the line
function Update-RunBat {
    if (-not (Test-Path $RunBat)) { throw (T 'run_ComfyUI.bat was not found. Run Update_ComfyUI.bat to create it.' 'No se encontró run_ComfyUI.bat. Ejecuta Update_ComfyUI.bat para crearlo.') }
    $txt = [IO.File]::ReadAllText($RunBat)
    if ($txt -match 'launch_config\.bat') { return }
    $m = [regex]::Match($txt, '(?m)^echo ComfyUI %COMFY_ARGS%')
    if (-not $m.Success) { throw (T 'run_ComfyUI.bat has a different format. Run Update_ComfyUI.bat to create it again.' 'run_ComfyUI.bat tiene otro formato. Ejecuta Update_ComfyUI.bat para volver a crearlo.') }
    $add = "rem Options saved with 4_Launch_Options.bat (replace the defaults above)`r`n" +
        "if exist `"%~dp0_tools\launch_config.bat`" call `"%~dp0_tools\launch_config.bat`"`r`n" +
        "if not exist `"%~dp0python_embeded\Lib\site-packages\sageattention`" set `"COMFY_ARGS=%COMFY_ARGS:--use-sage-attention=%`"`r`n"
    [IO.File]::WriteAllText($RunBat, $txt.Insert($m.Index, $add))
}

function Save-Config {
    $line = ConvertTo-ArgLine
    $err = Test-ArgLine $line
    if ($err) { Show-Msg "$(T 'ComfyUI would not start with these options:' 'ComfyUI no arrancaría con estas opciones:')`n`n$err" 'Error' | Out-Null; return $false }
    try {
        # defaults = no file, so run_ComfyUI.bat keeps deciding by itself (e.g. Sage installed later)
        $cur = $State; $curExtra = $Extra
        $script:State = @{}; Set-DefaultState; $def = ConvertTo-ArgLine
        $script:State = $cur; $script:Extra = $curExtra
        if ($line -eq $def) {
            if (Test-Path $ConfigFile) { Remove-Item -LiteralPath $ConfigFile -Force }
        } else {
            Update-RunBat
            $txt = "rem Created by 4_Launch_Options.bat - AcademiaSD`r`n"
            if ($line -match '[^\x20-\x7E]') { $txt += "chcp 65001 >nul`r`n" }
            $txt += "set `"COMFY_ARGS=$line`"`r`n"
            [IO.File]::WriteAllText($ConfigFile, $txt, $Utf8)
        }
    } catch { Show-Msg "$($_.Exception.Message)" 'Error' | Out-Null; return $false }
    $script:Dirty = $false
    return $true
}

$Hw = Get-Hardware
$Dirty = $false
$HasConfig = Import-Config

if ($SelfTest) {
    Write-Host "HW: $($Hw | ConvertTo-Json -Compress)"
    Write-Host "Options: $($Options.Count) | not in table: $(@($Options.Values | Where-Object { $_.En -and $_.En -eq $_.Es } | ForEach-Object { $_.Id }) -join ' ')"
    if ($SelfTest -eq 'default') { Set-DefaultState }
    if ($SelfTest -eq 'auto') { $r = Set-AutoState; $r.Yes | ForEach-Object { Write-Host " + $_" }; $r.No | ForEach-Object { Write-Host " - $_" } }
    $line = ConvertTo-ArgLine
    Write-Host "ARGS: $line"
    Write-Host "Validation: '$(Test-ArgLine $line)'"
    if ($SelfSave) { Write-Host "Saved: $(Save-Config)" }
    exit 0
}

# ---------------------------------------------------------------- UI
$UI = @{}
$Notes = ''
$TabIndex = 0

function Format-Tip([string]$Text) {
    $out = ''; $len = 0
    foreach ($w in $Text.Split(' ')) { if ($len + $w.Length -gt 75) { $out += "`n"; $len = 0 } elseif ($len) { $out += ' '; $len++ }; $out += $w; $len += $w.Length }
    return $out
}
function New-Btn([string]$Text, [int]$W) { $b = New-Object System.Windows.Forms.Button; $b.Text = $Text; $b.Width = $W; $b.Height = 34; return $b }

function Set-Dirty {
    $script:Dirty = $true
    $UI.Status.Text = (T 'Unsaved changes' 'Cambios sin guardar'); $UI.Status.ForeColor = 'DarkOrange'
}

function Update-Preview {
    $UI.Preview.Text = ConvertTo-ArgLine
    foreach ($t in $Tabs) {
        $page = $UI.Pages[$t]
        if (-not $page) { continue }
        $n = @($Options.Values | Where-Object { $_.Tab -eq $t -and $State[$_.Id].On }).Count
        $title = (Get-TabTitle $t) + $(if ($n) { " ($n)" } else { '' })
        if ($page.Text -ne $title) { $page.Text = $title }
    }
}

# state -> controls
function Sync-Controls {
    $script:Loading = $true
    foreach ($id in $UI.Rows.Keys) {
        $r = $UI.Rows[$id]; $s = $State[$id]
        if ($r.Check.Checked -ne $s.On) { $r.Check.Checked = $s.On }
        $r.Check.ForeColor = if ($s.On) { [System.Drawing.Color]::FromArgb(27, 110, 40) } else { [System.Drawing.SystemColors]::ControlText }
        if ($r.Value) {
            if ($r.Value -is [System.Windows.Forms.NumericUpDown]) {
                $d = [decimal]0
                if ([decimal]::TryParse("$($s.Value)", [Globalization.NumberStyles]::Float, $Inv, [ref]$d)) { $r.Value.Value = [math]::Min($r.Value.Maximum, [math]::Max($r.Value.Minimum, $d)) }
            } elseif ($r.Value -is [System.Windows.Forms.ComboBox]) { $r.Value.SelectedItem = "$($s.Value)" }
            elseif ($r.Value.Text -ne "$($s.Value)") { $r.Value.Text = "$($s.Value)" }
            $r.Value.Enabled = $s.On
            if ($r.Browse) { $r.Browse.Enabled = $s.On }
        }
    }
    if ($UI.Extra.Text -ne $Extra) { $UI.Extra.Text = $Extra }
    $script:Loading = $false
    Update-Preview
}

function Build-Form {
    $script:UI = @{ Rows = [ordered]@{}; Pages = @{} }
    $script:Loading = $true
    $bold = New-Object System.Drawing.Font('Segoe UI', 9.5, [System.Drawing.FontStyle]::Bold)

    $form = New-Object System.Windows.Forms.Form
    $form.Text = (T 'ComfyUI - Launch options - AcademiaSD' 'ComfyUI - Opciones de lanzamiento - AcademiaSD')
    $form.Size = New-Object System.Drawing.Size(1220, 800); $form.MinimumSize = New-Object System.Drawing.Size(980, 640)
    $form.StartPosition = 'CenterScreen'; $form.Font = New-Object System.Drawing.Font('Segoe UI', 9.5); $form.AutoScaleMode = 'Dpi'
    $UI.Form = $form

    $tip = New-Object System.Windows.Forms.ToolTip
    $tip.AutoPopDelay = 32000; $tip.InitialDelay = 300; $tip.ReshowDelay = 100

    # language tabs
    $langBar = New-Object System.Windows.Forms.FlowLayoutPanel
    $langBar.Dock = 'Top'; $langBar.Height = 34; $langBar.Padding = New-Object System.Windows.Forms.Padding(8, 4, 8, 0)
    $langBar.BackColor = [System.Drawing.Color]::FromArgb(236, 239, 244)
    $lblLang = New-Object System.Windows.Forms.Label; $lblLang.Text = 'Language / Idioma:'; $lblLang.AutoSize = $true; $lblLang.Margin = New-Object System.Windows.Forms.Padding(0, 6, 6, 0)
    $langBar.Controls.Add($lblLang)
    foreach ($l in @(@('en', 'English'), @('es', 'Español'))) {
        $on = ($l[0] -eq 'es') -eq $script:Es
        $r = New-Object System.Windows.Forms.RadioButton
        $r.Text = $l[1]; $r.Tag = $l[0]; $r.Appearance = 'Button'; $r.Width = 96; $r.Height = 26; $r.TextAlign = 'MiddleCenter'; $r.FlatStyle = 'Flat'
        $r.Margin = New-Object System.Windows.Forms.Padding(0, 0, 2, 0); $r.Checked = $on
        $r.FlatAppearance.CheckedBackColor = [System.Drawing.Color]::FromArgb(25, 118, 210)
        if ($on) { $r.ForeColor = 'White'; $r.Font = $bold }
        $r.Add_Click({
                if (($this.Tag -eq 'es') -eq $script:Es) { return }
                $script:Es = $this.Tag -eq 'es'
                try { Set-Content -LiteralPath $LangFile -Value $this.Tag -Encoding ASCII } catch {}
                $script:TabIndex = $UI.TabCtl.SelectedIndex
                $script:Rebuild = $true; $UI.Form.Close()
            })
        $langBar.Controls.Add($r)
    }

    # hardware + Auto
    $hwPanel = New-Object System.Windows.Forms.Panel
    $hwPanel.Dock = 'Top'; $hwPanel.Height = 154; $hwPanel.Padding = New-Object System.Windows.Forms.Padding(10, 8, 10, 8)
    $btnAuto = New-Object System.Windows.Forms.Button
    $btnAuto.Text = 'AUTO'; $btnAuto.Dock = 'Left'; $btnAuto.Width = 150; $btnAuto.FlatStyle = 'Flat'; $btnAuto.ForeColor = 'White'
    $btnAuto.BackColor = [System.Drawing.Color]::FromArgb(25, 118, 210); $btnAuto.Font = New-Object System.Drawing.Font('Segoe UI', 16, [System.Drawing.FontStyle]::Bold)
    $tip.SetToolTip($btnAuto, (Format-Tip (T 'Marks the best options for your GPU, VRAM, RAM, CPU and disks. It only changes speed, memory, cache, attention and precision options, and you can change them afterwards. Nothing is saved until you press Save Config.' 'Marca las mejores opciones para tu GPU, VRAM, RAM, CPU y discos. Solo cambia opciones de velocidad, memoria, caché, atención y precisión, y después puedes cambiarlas a mano. No se guarda nada hasta que pulses Guardar config.')))
    $lblHw = New-Object System.Windows.Forms.Label
    $lblHw.Dock = 'Top'; $lblHw.Height = 44; $lblHw.Padding = New-Object System.Windows.Forms.Padding(10, 0, 0, 0)
    $gpuTxt = if ($Hw.Gpu) { $Hw.Gpu } else { T 'not detected' 'no detectada' }
    if ($Hw.Vram -gt 0) { $gpuTxt += " ($([math]::Round($Hw.Vram)) GB VRAM)" }
    if ($Hw.Vendor -eq 'cpu') { $gpuTxt += (T ' - PyTorch for CPU installed' ' - PyTorch para CPU instalado') }
    $lblHw.Text = "GPU: $gpuTxt     RAM: $([math]::Round($Hw.Ram)) GB`nCPU: $($Hw.Cpu) ($($Hw.Cores) $(T 'cores' 'núcleos'))     $(T 'Disks' 'Discos'): $($Hw.Disk)"
    $notesBox = New-Object System.Windows.Forms.TextBox
    $notesBox.Multiline = $true; $notesBox.ReadOnly = $true; $notesBox.ScrollBars = 'Vertical'; $notesBox.Dock = 'Fill'; $notesBox.BackColor = [System.Drawing.Color]::FromArgb(250, 251, 253)
    $notesHost = New-Object System.Windows.Forms.Panel; $notesHost.Dock = 'Fill'; $notesHost.Padding = New-Object System.Windows.Forms.Padding(10, 0, 0, 0)
    $notesHost.Controls.Add($notesBox); $notesHost.Controls.Add($lblHw)
    $hwPanel.Controls.Add($notesHost); $hwPanel.Controls.Add($btnAuto)
    $UI.Notes = $notesBox

    # tabs with one row per option
    $tabCtl = New-Object System.Windows.Forms.TabControl; $tabCtl.Dock = 'Fill'
    $UI.TabCtl = $tabCtl
    foreach ($t in $Tabs) {
        $opts = if ($t -eq 'main') { @($MainIds | Where-Object { $Options.Contains($_) } | ForEach-Object { $Options[$_] }) } else { @($Options.Values | Where-Object { $_.Tab -eq $t }) }
        if (-not $opts.Count) { continue }
        $page = New-Object System.Windows.Forms.TabPage; $page.Text = Get-TabTitle $t; $page.BackColor = 'White'; $page.AutoScroll = $true
        $grid = New-Object System.Windows.Forms.TableLayoutPanel
        $grid.Dock = 'Top'; $grid.AutoSize = $true; $grid.ColumnCount = 3; $grid.Padding = New-Object System.Windows.Forms.Padding(8, 6, 8, 6)
        [void]$grid.ColumnStyles.Add((New-Object System.Windows.Forms.ColumnStyle('Absolute', 270)))
        [void]$grid.ColumnStyles.Add((New-Object System.Windows.Forms.ColumnStyle('Absolute', $(if ($t -eq 'folders') { 330 } else { 190 }))))
        [void]$grid.ColumnStyles.Add((New-Object System.Windows.Forms.ColumnStyle('Percent', 100)))
        $row = 0
        foreach ($o in $opts) {
            [void]$grid.RowStyles.Add((New-Object System.Windows.Forms.RowStyle('Absolute', 34)))
            $text = T $o.En $o.Es
            $label = $o.Id.Replace(':', ' ')
            $tipText = "$label`n`n$(Format-Tip $text)"
            $chk = New-Object System.Windows.Forms.CheckBox
            $chk.Text = $label; $chk.Tag = $o.Id; $chk.Dock = 'Fill'; $chk.Font = $bold
            $chk.Add_CheckedChanged({
                    if ($script:Loading) { return }
                    if ($this.Checked) { [void](Set-Option $this.Tag) } else { $State[$this.Tag].On = $false }
                    Sync-Controls; Set-Dirty
                })
            $grid.Controls.Add($chk, 0, $row); $tip.SetToolTip($chk, $tipText)

            $val = $null; $browse = $null
            switch ($o.Kind) {
                { $_ -in 'num', 'int' } {
                    $val = New-Object System.Windows.Forms.NumericUpDown; $val.Maximum = 100000; $val.Minimum = 0; $val.Width = 90
                    if ($_ -eq 'num') { $val.DecimalPlaces = 1; $val.Increment = 0.5 }
                    $val.Add_ValueChanged({ if (-not $script:Loading) { $State[$this.Tag].Value = $this.Value.ToString($Inv); Update-Preview; Set-Dirty } })
                }
                'choice' {
                    $val = New-Object System.Windows.Forms.ComboBox; $val.DropDownStyle = 'DropDownList'; $val.Width = 130
                    [void]$val.Items.AddRange([object[]]@($CliByFlag[$o.Id].choices))
                    $val.Add_SelectedIndexChanged({ if (-not $script:Loading) { $State[$this.Tag].Value = "$($this.SelectedItem)"; Update-Preview; Set-Dirty } })
                }
                { $_ -in 'raw', 'dir', 'file' } {
                    $val = New-Object System.Windows.Forms.TextBox; $val.Width = $(if ($t -eq 'folders') { 275 } elseif ($_ -eq 'raw') { 175 } else { 135 })
                    $val.Add_TextChanged({ if (-not $script:Loading) { $State[$this.Tag].Value = $this.Text; Update-Preview; Set-Dirty } })
                    if ($_ -ne 'raw') {
                        $browse = New-Object System.Windows.Forms.Button; $browse.Text = '...'; $browse.Width = 36; $browse.Height = 26; $browse.Tag = $o.Id
                        $browse.Add_Click({
                                $dlg = if ($Options[$this.Tag].Kind -eq 'dir') { New-Object System.Windows.Forms.FolderBrowserDialog } else { New-Object System.Windows.Forms.OpenFileDialog }
                                if ($dlg.ShowDialog($UI.Form) -ne 'OK') { return }
                                $UI.Rows[$this.Tag].Value.Text = if ($dlg -is [System.Windows.Forms.OpenFileDialog]) { $dlg.FileName } else { $dlg.SelectedPath }
                            })
                    }
                }
            }
            if ($val) {
                $val.Tag = $o.Id
                $cell = New-Object System.Windows.Forms.FlowLayoutPanel; $cell.Dock = 'Fill'; $cell.WrapContents = $false; $cell.Margin = New-Object System.Windows.Forms.Padding(0, 2, 0, 0)
                $cell.Controls.Add($val); if ($browse) { $cell.Controls.Add($browse) }
                $grid.Controls.Add($cell, 1, $row); $tip.SetToolTip($val, $tipText)
            }
            $lbl = New-Object System.Windows.Forms.Label
            $lbl.Text = $text; $lbl.Dock = 'Fill'; $lbl.AutoEllipsis = $true; $lbl.TextAlign = 'MiddleLeft'; $lbl.ForeColor = [System.Drawing.Color]::FromArgb(70, 70, 70)
            $lbl.Font = New-Object System.Drawing.Font('Segoe UI', 8.5); $lbl.UseMnemonic = $false
            $grid.Controls.Add($lbl, 2, $row); $tip.SetToolTip($lbl, $tipText)
            $UI.Rows[$o.Id] = @{ Check = $chk; Value = $val; Browse = $browse }
            $row++
        }
        $grid.RowCount = $row
        $page.Controls.Add($grid); $tabCtl.TabPages.Add($page); $UI.Pages[$t] = $page
    }

    # bottom: extra arguments, resulting command and buttons
    $bottom = New-Object System.Windows.Forms.TableLayoutPanel
    $bottom.Dock = 'Bottom'; $bottom.Height = 146; $bottom.ColumnCount = 2; $bottom.RowCount = 3; $bottom.Padding = New-Object System.Windows.Forms.Padding(10, 6, 10, 6)
    [void]$bottom.ColumnStyles.Add((New-Object System.Windows.Forms.ColumnStyle('Absolute', 170))); [void]$bottom.ColumnStyles.Add((New-Object System.Windows.Forms.ColumnStyle('Percent', 100)))
    foreach ($hgt in 32, 56, 44) { [void]$bottom.RowStyles.Add((New-Object System.Windows.Forms.RowStyle('Absolute', $hgt))) }
    $l1 = New-Object System.Windows.Forms.Label; $l1.Text = (T 'Extra arguments:' 'Argumentos extra:'); $l1.Dock = 'Fill'; $l1.TextAlign = 'MiddleLeft'
    $txtExtra = New-Object System.Windows.Forms.TextBox; $txtExtra.Dock = 'Fill'
    $tip.SetToolTip($txtExtra, (Format-Tip (T 'Any other option, written exactly as in the command line.' 'Cualquier otra opción, escrita igual que en la línea de comandos.')))
    $txtExtra.Add_TextChanged({ if (-not $script:Loading) { $script:Extra = $this.Text; Update-Preview; Set-Dirty } })
    $l2 = New-Object System.Windows.Forms.Label; $l2.Text = (T 'Resulting command:' 'Comando resultante:'); $l2.Dock = 'Fill'; $l2.TextAlign = 'MiddleLeft'
    $prev = New-Object System.Windows.Forms.TextBox; $prev.Dock = 'Fill'; $prev.ReadOnly = $true; $prev.Multiline = $true; $prev.ScrollBars = 'Vertical'; $prev.Font = New-Object System.Drawing.Font('Consolas', 9)
    $bottom.Controls.Add($l1, 0, 0); $bottom.Controls.Add($txtExtra, 1, 0); $bottom.Controls.Add($l2, 0, 1); $bottom.Controls.Add($prev, 1, 1)
    $UI.Extra = $txtExtra; $UI.Preview = $prev

    $bar = New-Object System.Windows.Forms.Panel; $bar.Dock = 'Fill'; $bar.Margin = New-Object System.Windows.Forms.Padding(0, 4, 0, 0)
    $status = New-Object System.Windows.Forms.Label; $status.Dock = 'Fill'; $status.TextAlign = 'MiddleLeft'
    $btnDef = New-Btn (T 'Restore Default' 'Restaurar valores') 170; $btnDef.Dock = 'Right'
    $btnSave = New-Btn (T 'Save Config' 'Guardar config') 170; $btnSave.Dock = 'Right'; $btnSave.FlatStyle = 'Flat'; $btnSave.ForeColor = 'White'; $btnSave.BackColor = [System.Drawing.Color]::FromArgb(46, 125, 50)
    $btnClose = New-Btn (T 'Close' 'Cerrar') 110; $btnClose.Dock = 'Right'
    $tip.SetToolTip($btnDef, (Format-Tip (T 'Puts back the options of the installer in all the tabs. Press Save Config to apply it.' 'Vuelve a las opciones del instalador en todas las pestañas. Pulsa Guardar config para aplicarlo.')))
    $tip.SetToolTip($btnSave, (Format-Tip (T 'Checks the options with ComfyUI and saves them. run_ComfyUI.bat uses them on the next start.' 'Comprueba las opciones con ComfyUI y las guarda. run_ComfyUI.bat las usa en el siguiente arranque.')))
    $bar.Controls.AddRange([System.Windows.Forms.Control[]]@($status, $btnDef, $btnSave, $btnClose))
    $bottom.Controls.Add($bar, 0, 2); $bottom.SetColumnSpan($bar, 2)
    $UI.Status = $status

    $btnAuto.Add_Click({
            $r = Set-AutoState
            $nl = [Environment]::NewLine
            $script:Notes = (T 'MARKED (you can unmark any of them in the Main tab):' 'MARCADO (puedes desmarcar lo que quieras en la pestaña Principales):') + $nl + ((@($r.Yes) | ForEach-Object { "  + $_" }) -join $nl)
            if (-not $r.Yes.Count) { $script:Notes += (T '  nothing: the ComfyUI defaults are already the best for this PC.' '  nada: los valores por defecto de ComfyUI ya son los mejores para este PC.') }
            if ($r.No.Count) { $script:Notes += $nl + (T 'LEFT AS IS:' 'SIN MARCAR:') + $nl + ((@($r.No) | ForEach-Object { "  - $_" }) -join $nl) }
            $UI.Notes.Text = $script:Notes
            $UI.TabCtl.SelectedIndex = 0
            Sync-Controls; Set-Dirty
        })
    $btnDef.Add_Click({ Set-DefaultState; $script:Notes = ''; $UI.Notes.Text = (T 'Installer options restored. Press Save Config to apply.' 'Opciones del instalador restauradas. Pulsa Guardar config para aplicarlo.'); Sync-Controls; Set-Dirty })
    $btnSave.Add_Click({
            $UI.Form.Cursor = 'WaitCursor'
            $ok = Save-Config
            $UI.Form.Cursor = 'Default'
            if ($ok) { $UI.Status.Text = (T "Saved $(Get-Date -Format 'HH:mm:ss'). Restart ComfyUI with run_ComfyUI.bat to apply." "Guardado $(Get-Date -Format 'HH:mm:ss'). Reinicia ComfyUI con run_ComfyUI.bat para aplicarlo."); $UI.Status.ForeColor = 'Green' }
        })
    $btnClose.Add_Click({ $UI.Form.Close() })
    $form.Add_FormClosing({
            param($s, $e)
            if ($script:Rebuild -or -not $script:Dirty) { return }
            $a = Show-Msg (T 'Save changes before closing?' '¿Guardar los cambios antes de cerrar?') 'Question' 'YesNoCancel'
            if ($a -eq 'Cancel') { $e.Cancel = $true } elseif ($a -eq 'Yes' -and -not (Save-Config)) { $e.Cancel = $true }
        })

    $form.Controls.Add($tabCtl); $form.Controls.Add($bottom); $form.Controls.Add($hwPanel); $form.Controls.Add($langBar)
    Sync-Controls
    $tabCtl.SelectedIndex = $script:TabIndex
    $notesBox.Text = if ($script:Notes) { $script:Notes } else { T 'Press AUTO to mark the best options for this PC, or choose them yourself. Hover over an option to see what it does.' 'Pulsa AUTO para marcar las mejores opciones para este PC, o elígelas tú. Pasa el ratón por una opción para ver qué hace.' }
    if ($script:Dirty) { Set-Dirty }
    elseif ($script:HasConfig) { $status.Text = (T 'Loaded your saved config' 'Cargada tu configuración guardada') }
    else { $status.Text = (T 'Installer defaults (nothing saved yet)' 'Valores del instalador (aún no has guardado nada)') }
    return $form
}

try {
    do {
        $Rebuild = $false
        $form = Build-Form | Select-Object -Last 1
        # the language changes: explanations are written again in the new one
        [void]$form.ShowDialog()
        $form.Dispose()
        if ($Rebuild) { $Notes = '' }
    } while ($Rebuild)
} catch {
    Show-Msg "$($_.Exception.Message)`n`n$($_.ScriptStackTrace)" 'Error' | Out-Null
}
