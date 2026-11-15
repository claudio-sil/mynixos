
{ self, inputs, ... }:

{
  perSystem = { pkgs, ... }: {
    devShells.ollama-blender-ai = pkgs.mkShell {
      name = "blender-ai-dev";

      packages = with pkgs; [
        ollama-cuda
        curl
        coreutils
        procps
      ];

      OLLAMA_HOST = "127.0.0.1:11434";
      OLLAMA_KEEP_ALIVE = "5m";

      shellHook = ''
        export OLLAMA_MODELS="''${XDG_DATA_HOME:-$HOME/.local/share}/ollama/models"
        mkdir -p "$OLLAMA_MODELS"

        echo
        echo "=== Blender AI development environment ==="

        if curl -fsS "$OLLAMA_HOST/api/tags" >/dev/null 2>&1; then
          echo "ERROR: Another Ollama server is already running."
          echo "Stop it before entering this environment."
          return 1
        fi

        LOG_FILE="''${TMPDIR:-/tmp}/ollama-blender-ai.log"

        ollama serve > "$LOG_FILE" 2>&1 &
        OLLAMA_PID=$!
        disown "$OLLAMA_PID"

        ollama_cleanup() {
          echo
          echo "Stopping Ollama server (PID: $OLLAMA_PID)..."

          kill -TERM "$OLLAMA_PID" 2>/dev/null || true
          wait "$OLLAMA_PID" 2>/dev/null || true

          echo "Ollama stopped."
        }

        trap ollama_cleanup EXIT
        trap 'exit 130' INT
        trap 'exit 143' TERM

        echo "Waiting for Ollama..."

        for i in $(seq 1 30); do
          if curl -fsS "$OLLAMA_HOST/api/tags" >/dev/null 2>&1; then
            break
          fi

          if ! kill -0 "$OLLAMA_PID" 2>/dev/null; then
            echo "Ollama failed to start:"
            cat "$LOG_FILE"
            return 1
          fi

          sleep 1
        done

        if ! curl -fsS "$OLLAMA_HOST/api/tags" >/dev/null 2>&1; then
          echo "Ollama startup timed out:"
          cat "$LOG_FILE"
          return 1
        fi

        echo
        echo "Ollama is ready."
        echo "Models directory: $OLLAMA_MODELS"
        echo "API: $OLLAMA_HOST"
        echo
        echo "Commands:"
        echo "  ollama list"
        echo "  ollama pull qwen2.5-coder:7b"
        echo "  blender"
        echo "  nvidia-smi"
        echo
        echo "Exit this development shell to stop Ollama."
        echo
      '';
    };
  };
}

