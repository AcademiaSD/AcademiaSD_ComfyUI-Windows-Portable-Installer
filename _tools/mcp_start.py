# AcademiaSD - starts the official ComfyUI MCP server (comfy-mcp) for THIS portable ComfyUI.
# The AI agent runs:  _tools\mcp\env\Scripts\python.exe _tools\mcp_start.py
#
#   (no arguments)  stdio: the agent starts and closes it by itself
#   --http          http://127.0.0.1:8765/mcp for agents that ask for a URL (this PC only)
#   --check         starts it, asks for its tools and closes it
import json
import os
import re
import subprocess
import sys

TOOLS = os.path.dirname(os.path.abspath(__file__))
BASE = os.path.dirname(TOOLS)


def comfy_url():
    """Address of run_ComfyUI.bat, also when it was changed with 4_Launch_Options.bat"""
    args = ""
    try:
        with open(os.path.join(TOOLS, "launch_config.bat"), encoding="utf-8", errors="replace") as f:
            args = f.read()
    except OSError:
        pass
    port = re.search(r"--port[ =](\d+)", args)
    listen = re.search(r"--listen[ =](\d+\.\d+\.\d+\.\d+)", args)
    host = listen.group(1) if listen and listen.group(1) != "0.0.0.0" else "127.0.0.1"
    return "http://%s:%s" % (host, port.group(1) if port else "8188")


def prepare():
    env = os.environ
    env["COMFY_BIN"] = os.path.join(TOOLS, "mcp", "env", "Scripts", "comfy.exe")
    env["COMFY_PROJECT"] = os.path.join(BASE, "ComfyUI")
    env["COMFY_LOCAL_URL"] = comfy_url()
    # nodes installed by the agent must go to python_embeded, not to the Python of the MCP
    env["VIRTUAL_ENV"] = os.path.join(TOOLS, "mcp", "comfy_python")
    env.setdefault("DO_NOT_TRACK", "1")
    env["PYTHONIOENCODING"] = "utf-8"
    git = os.path.join(TOOLS, "git", "cmd")
    if os.path.isfile(os.path.join(git, "git.exe")):
        env["PATH"] = git + os.pathsep + env.get("PATH", "")
        env["GIT_PYTHON_GIT_EXECUTABLE"] = os.path.join(git, "git.exe")


def check():
    server = subprocess.Popen([sys.executable, os.path.abspath(__file__)], stdin=subprocess.PIPE, stdout=subprocess.PIPE,
                              stderr=subprocess.DEVNULL, text=True, encoding="utf-8")

    def send(method, params=None, number=None):
        message = {"jsonrpc": "2.0", "method": method}
        if params is not None:
            message["params"] = params
        if number:
            message["id"] = number
        server.stdin.write(json.dumps(message) + "\n")
        server.stdin.flush()
        while number:
            line = server.stdout.readline()
            if not line:
                raise RuntimeError("the MCP server closed")
            answer = json.loads(line)
            if answer.get("id") == number:
                return answer["result"]

    try:
        info = send("initialize", {"protocolVersion": "2025-06-18", "capabilities": {},
                                   "clientInfo": {"name": "check", "version": "1"}}, 1)["serverInfo"]
        send("notifications/initialized")
        tools = send("tools/list", {}, 2)["tools"]
        print("%s %s - %d tools" % (info["name"], info["version"], len(tools)))
    finally:
        server.stdin.close()
        try:
            server.wait(20)
        except subprocess.TimeoutExpired:
            server.kill()


if __name__ == "__main__":
    if "--check" in sys.argv:
        check()
        sys.exit(0)
    prepare()
    if "--http" in sys.argv:
        os.environ["COMFY_MCP_TRANSPORT"] = "http"
        os.environ["COMFY_MCP_HOST"] = "127.0.0.1"
        os.environ.setdefault("COMFY_MCP_PORT", "8765")
    else:
        os.environ["COMFY_MCP_TRANSPORT"] = "stdio"
    from comfy_mcp.server import main

    main([])
