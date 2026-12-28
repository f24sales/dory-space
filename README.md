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

GitHub Actions builds on push to `main` and pushes
`ghcr.io/f24sales/dory-space:latest` plus a CalVer date tag.
No API keys or tokens are stored in this repo or image.
