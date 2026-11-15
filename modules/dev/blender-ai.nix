{ self, inputs, ... }:

{
  perSystem = { pkgs, ... }:
  let
    llamaCppCuda = pkgs.llama-cpp.override { cudaSupport = true; };
  in
  {
    devShells.blender-ai = pkgs.mkShell {
      name = "blender-ai-llama-dev";

      packages = with pkgs; [
        llamaCppCuda
        curl
        coreutils
        procps
      ];

      LLAMA_HOST = "127.0.0.1:8080";

      shellHook = ''
        export LLAMA_MODEL_DIR="$HOME/.local/share/llama.cpp/models"
        mkdir -p "$LLAMA_MODEL_DIR"
        export LD_LIBRARY_PATH="/run/opengl-driver/lib:$LD_LIBRARY_PATH"

        echo
        echo "=== Blender + llama.cpp Router Environment ==="

        # Check if already running
        if curl -fsS "$LLAMA_HOST/health" >/dev/null 2>&1 || curl -fsS "$LLAMA_HOST/v1/models" >/dev/null 2>&1; then
          echo "ERROR: A server is already running on $LLAMA_HOST."
          echo "Run: pkill -9 -f llama-server"
          return 1
        fi

        LOG_FILE="/tmp/llama-server-blender.log"

        # Start llama-server router detached completely from stdin/out
        nohup llama-server \
          --host 127.0.0.1 \
          --port 8080 \
          --models-dir "$LLAMA_MODEL_DIR" \
          --models-max 1 \
          --parallel 1 \
          --ctx-size 16384 \
          --n-predict -1 \
          --threads 4 \
          --cache-type-k q8_0 \
          --cache-type-v q8_0 \
          --fit-target 1536 \
          -ub 1024 \
          --no-reasoning-preserve \
          > "$LOG_FILE" 2>&1 < /dev/null &

        LLAMA_PID=$!

        llama_cleanup() {
          echo
          echo "Stopping llama-server..."
          pkill -9 -f llama-server 2>/dev/null || true
          echo "llama-server stopped. Memory freed."
        }

        trap llama_cleanup EXIT
        trap 'exit 130' INT
        trap 'exit 143' TERM

        echo "Waiting for router to initialize..."
        for i in $(seq 1 30); do
          if curl -fsS "$LLAMA_HOST/health" >/dev/null 2>&1 || curl -fsS "$LLAMA_HOST/v1/models" >/dev/null 2>&1; then
            break
          fi
          sleep 1
        done

        echo
        echo "llama-server router ready on http://$LLAMA_HOST"
        echo "Active models in folder:"
        ls -1 "$LLAMA_MODEL_DIR"/*.gguf 2>/dev/null | xargs -n 1 basename
        echo
        echo "NOTE: For images/screenshots, pick 'qwen2-vl-7b' in the Web UI."
        echo "      'Qwen3.6-35B' will offload to CPU RAM and run slowly (~3.8 t/s)."
        echo
      '';
    };
  };
}
