# Dory2.0-4B for HF Space (ZeroGPU) - llama.cpp fork with dory2 arch
# Fork: shan18/llama.cpp branch nemotron-academia, pinned commit
# Weights: community Q4_K_M quant (maternion) for size; official BF16 GGUF is 8.24 GB
FROM nvidia/cuda:12.8.1-devel-ubuntu24.04 AS build
ENV DEBIAN_FRONTEND=noninteractive
RUN apt-get update && apt-get install -y --no-install-recommends \
    git cmake build-essential libcurl4-openssl-dev ca-certificates curl \
 && rm -rf /var/lib/apt/lists/*
WORKDIR /src
RUN git clone --branch nemotron-academia https://github.com/shan18/llama.cpp.git llama.cpp \
 && cd llama.cpp && git checkout --detach c7a2009584dce855eb7dece379010e89f1ceb521
# Link against the CUDA driver stub: the devel image ships libcuda.so only
# under .../lib/stubs, which is not in the linker search path. Without this,
# libggml-cuda.so gets DT_NEEDED libcuda.so.1 and the final llama-server
# link fails with undefined cu* references (run 52383668894).
RUN ls -la /usr/local/cuda/lib64/stubs/ \
 && stub=/usr/local/cuda/lib64/stubs/libcuda.so \
 && test -e "$stub" && echo "CUDA driver stub: $stub" \
 && ln -sf libcuda.so /usr/local/cuda/lib64/stubs/libcuda.so.1 \
 && ln -sf "$stub" /usr/lib/x86_64-linux-gnu/libcuda.so.1 \
 && ln -sf "$stub" /usr/lib/x86_64-linux-gnu/libcuda.so \
 && ldconfig && ldconfig -p | grep libcuda
ENV LIBRARY_PATH=/usr/local/cuda/lib64/stubs:/usr/local/cuda/targets/x86_64-linux/lib/stubs
# CUDA archs: ZeroGPU H200 (90) and A100 (80) only, keeps Actions build fast
RUN cmake -S llama.cpp -B build -DGGML_CUDA=ON -DCMAKE_BUILD_TYPE=Release \
      -DCMAKE_CUDA_ARCHITECTURES="80;90" -DLLAMA_CURL=ON -DLLAMA_BUILD_SERVER=ON \
      -DCMAKE_EXE_LINKER_FLAGS="-Wl,-rpath-link,/usr/local/cuda/lib64/stubs" \
      -DCMAKE_SHARED_LINKER_FLAGS="-Wl,-rpath-link,/usr/local/cuda/lib64/stubs" \
 && cmake --build build --config Release -j"$(nproc)" --target llama-server \
 && ldd build/bin/llama-server

FROM nvidia/cuda:12.8.1-runtime-ubuntu24.04
ENV DEBIAN_FRONTEND=noninteractive
RUN apt-get update && apt-get install -y --no-install-recommends \
    libcurl4t64 ca-certificates curl libgomp1 \
 && rm -rf /var/lib/apt/lists/* \
 && (id -u 1000 >/dev/null 2>&1 || useradd -m -u 1000 user) && mkdir -p /home/user && chown 1000:1000 /home/user
COPY --from=build /src/build/bin/ /usr/local/bin/
RUN chmod +x /usr/local/bin/llama-server && ldconfig || true
# Shared libs (libggml-cuda etc.) sit next to the binary; the real
# libcuda.so.1 is injected by the GPU host at runtime.
ENV LD_LIBRARY_PATH=/usr/local/bin:/usr/local/cuda/lib64
# Download weights at build time so Space cold start is fast.
# Q4_K_M community quant ~2.76 GB. Override MODEL_URL/MODEL_FILE at build if needed.
ARG MODEL_URL=https://huggingface.co/maternion/Nemotron-Labs-Dory2.0-4B-GGUF/resolve/main/NVIDIA-Nemotron-Labs-Dory2.0-4B-Q4_K_M.gguf
ARG MODEL_FILE=dory-q4_k_m.gguf
RUN mkdir -p /models && curl -L --fail -o /models/${MODEL_FILE} "${MODEL_URL}" \
 && chown -R 1000:1000 /models
ENV MODEL_FILE=${MODEL_FILE} HOME=/home/user
USER 1000
WORKDIR /home/user
EXPOSE 7860
# HF Space default port 7860. Loops: fork may accept extra args via DORY_EXTRA_ARGS,
# e.g. loop count if supported in this build; check llama-server --help.
ENV DORY_EXTRA_ARGS="" CTX_SIZE=32768 N_GPU_LAYERS=999
CMD ["sh","-c","exec llama-server -m /models/${MODEL_FILE} --alias dory --host 0.0.0.0 --port 7860 -ngl ${N_GPU_LAYERS} --ctx-size ${CTX_SIZE} ${DORY_EXTRA_ARGS}"]
