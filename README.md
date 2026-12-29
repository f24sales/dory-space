# dory-space

NVIDIA Nemotron Labs Dory2.0-4B (released 2026-12-22) served by llama-server,
packaged for a Hugging Face Space (Docker SDK, ZeroGPU free tier).

Dory is a 4B looped model: the same block runs 1-4 times per token, more loops
trade compute for accuracy. 256k native context, English only. Stable
llama.cpp/vLLM do not support the dory2 architecture yet, so this image builds
the fork `shan18/llama.cpp`, branch `nemotron-academia`, pinned commit
`c7a2009584dce855eb7dece379010e89f1ceb521`, with CUDA.

Weights: community Q4_K_M GGUF from `maternion/Nemotron-Labs-Dory2.0-4B-GGUF`
(~2.76 GB), baked into the image for fast Space cold start. NVIDIA's official
GGUF is BF16 only (~8.24 GB); swap via build args `MODEL_URL`/`MODEL_FILE`.

## Use as HF Space

1. Create a Space, SDK: Docker.
2. In the Space repo, add a `Dockerfile` containing only:
   `FROM ghcr.io/f24sales/dory-space:latest`
   (GHCR package must be public, or use a Space secret / private registry auth.)
3. Select ZeroGPU hardware. Free tier: 5 minutes GPU time per day, resets
   24 h after first use. Expect queueing and cold starts; this is a test rig,
   not a production route.
4. The server listens on port 7860, OpenAI-compatible API at `/v1`,
   model alias `dory`. Example: `POST /v1/chat/completions` with
   `{"model":"dory","messages":[{"role":"user","content":"Hello"}]}`.

## Config (env)

- `CTX_SIZE` (default 32768; raise toward 262144 if VRAM allows)
- `N_GPU_LAYERS` (default 999)
- `DORY_EXTRA_ARGS` (passed to llama-server; loop-count flag depends on the
  fork build, check `llama-server --help` in the running container)

## Build

GitHub Actions builds on push to `main` and publishes both artifacts from
the same build, CalVer versioned as `YYYY.MM.N` (N counts successful builds within
the month, starting at 1):

1. Docker image `ghcr.io/f24sales/dory-space:latest` plus a CalVer tag,
   e.g. `ghcr.io/f24sales/dory-space:2026.12.1`.
2. Tarball artifact on the matching GitHub Release (tag = CalVer):
   `llama-server` + llama/ggml/CUDA shared libs (no libcuda stub; the real
   `libcuda.so.1` comes from the GPU host) + Q4_K_M GGUF + `run.sh`, for
   environments without Docker, e.g. a Gradio ZeroGPU Space. GitHub caps
   release assets at 2 GB per file and the GGUF alone is ~2.76 GB, so the
   tarball is split into parts:

       cat dory-space-2026.12.1.tar.gz.part* > dory-space-2026.12.1.tar.gz
       sha256sum -c dory-space-2026.12.1.tar.gz.sha256
       tar -xzf dory-space-2026.12.1.tar.gz
       cd dory-space && ./run.sh

   Stable latest download URLs:

       https://github.com/f24sales/dory-space/releases/latest/download/dory-space-latest.tar.gz.part00
       https://github.com/f24sales/dory-space/releases/latest/download/dory-space-latest.tar.gz.part01
       (further .partNN assets if present; download all parts)

No API keys or tokens are stored in this repo or image.
