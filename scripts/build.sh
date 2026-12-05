#!/usr/bin/env bash
set -Eeuo pipefail
trap 'rc=$?; echo "BUILD ERROR: line $LINENO, exit $rc: $BASH_COMMAND" >&2; exit "$rc"' ERR
ROOT=$(cd "$(dirname "$0")/.." && pwd)
: "${ANDROID_NDK:?Impostare ANDROID_NDK alla directory NDK r28c}"
JOBS=${JOBS:-4}
WORK="$ROOT/work"
OUT="$ROOT/dist/ORION-MobileMoE-ARM64"
mkdir -p "$WORK" "$OUT"
python -m pip install torch==2.15.0 --index-url https://download.pytorch.org/whl/cpu
python -m pip install executorch==1.6.0 'cmake==3.31.10'
if [[ ! -d "$WORK/executorch/.git" ]]; then
  git clone --branch v1.6.0 --recurse-submodules --shallow-submodules --depth 1 https://github.com/pytorch/executorch.git "$WORK/executorch"
fi
cd "$WORK/executorch"
echo "=== Verify ExecuTorch release ==="
git rev-parse HEAD
if ! git rev-parse --verify 'refs/tags/v1.6.0^{commit}' >/dev/null 2>&1; then
  git fetch --depth 1 origin refs/tags/v1.6.0:refs/tags/v1.6.0
fi
EXPECTED=$(git rev-parse 'refs/tags/v1.6.0^{commit}')
ACTUAL=$(git rev-parse HEAD)
if [[ "$ACTUAL" != "$EXPECTED" ]]; then
  echo "Version mismatch: HEAD=$ACTUAL expected=$EXPECTED" >&2
  exit 1
fi
echo "ExecuTorch v1.6.0 verified: $ACTUAL"
echo "=== Configure Android ARM64 ==="
TORCH_CMAKE=$(python -c 'import torch; print(torch.utils.cmake_prefix_path)')
TORCH_LIB=$(python -c 'import torch,pathlib; print(pathlib.Path(torch.__file__).parent / "lib/libtorch.so")')
PYTHON=$(command -v python)
BUILD="$PWD/cmake-out-android"
common=("-DCMAKE_TOOLCHAIN_FILE=$ANDROID_NDK/build/cmake/android.toolchain.cmake" -DANDROID_ABI=arm64-v8a -DANDROID_PLATFORM=android-23 "-DCMAKE_INSTALL_PREFIX=$BUILD" -DCMAKE_BUILD_TYPE=Release "-DPYTHON_EXECUTABLE=$PYTHON" -DEXECUTORCH_BUILD_XNNPACK=ON -DEXECUTORCH_BUILD_KERNELS_OPTIMIZED=ON -DEXECUTORCH_BUILD_KERNELS_QUANTIZED=ON -DEXECUTORCH_BUILD_KERNELS_LLM=ON)
cmake -S . -B "$BUILD" "${common[@]}" \
 -DEXECUTORCH_BUILD_EXTENSION_DATA_LOADER=ON -DEXECUTORCH_BUILD_EXTENSION_FLAT_TENSOR=ON \
 -DEXECUTORCH_BUILD_EXTENSION_MODULE=ON -DEXECUTORCH_BUILD_EXTENSION_TENSOR=ON \
 -DEXECUTORCH_BUILD_EXTENSION_NAMED_DATA_MAP=ON -DEXECUTORCH_BUILD_EXTENSION_LLM=ON \
 -DEXECUTORCH_BUILD_EXTENSION_LLM_RUNNER=ON -DEXECUTORCH_ENABLE_LOGGING=1 \
 -DEXECUTORCH_BUILD_KERNELS_TORCHAO=ON -DEXECUTORCH_BUILD_KERNELS_LLM_QUANTIZED_MOE_OPTIMIZED=ON \
 "-DTorch_DIR=$TORCH_CMAKE/Torch" "-DCaffe2_DIR=$TORCH_CMAKE/Caffe2" "-DTORCH_LIBRARY=$TORCH_LIB"
cmake --build "$BUILD" --parallel "$JOBS" --target install --config Release
cmake -S examples/models/llama -B "$BUILD/examples/models/llama" "${common[@]}" -DSUPPORT_REGEX_LOOKAHEAD=ON
cmake --build "$BUILD/examples/models/llama" --parallel "$JOBS" --config Release
RUNNER="$BUILD/examples/models/llama/llama_main"
test -s "$RUNNER"
install -m 755 "$RUNNER" "$OUT/llama_main"
READELF="$ANDROID_NDK/toolchains/llvm/prebuilt/linux-x86_64/bin/llvm-readelf"
"$READELF" -h "$RUNNER" | tee "$OUT/elf-header.txt"
grep -q AArch64 "$OUT/elf-header.txt"
"$READELF" -d "$RUNNER" | tee "$OUT/elf-dependencies.txt"
if grep -q 'libc++_shared.so' "$OUT/elf-dependencies.txt"; then
  cp "$ANDROID_NDK/toolchains/llvm/prebuilt/linux-x86_64/sysroot/usr/lib/aarch64-linux-android/libc++_shared.so" "$OUT/"
fi
python - "$OUT/elf-dependencies.txt" <<'PY'
import re,sys
from pathlib import Path
needed = re.findall(r'\(NEEDED\).*?\[(.*?)\]',Path(sys.argv[1]).read_text())
allowed={'libc.so','libm.so','libdl.so','liblog.so','libandroid.so','libc++_shared.so','libz.so','libatomic.so'}
unknown=set(needed)-allowed
if unknown: raise SystemExit('Dipendenze native da verificare: '+', '.join(sorted(unknown)))
PY
cp "$ROOT/scripts/run-mobilemoe.sh" "$ROOT/scripts/download-model.sh" "$ROOT/README.md" "$OUT/"
chmod +x "$OUT/"*.sh
cp LICENSE "$OUT/LICENSE-ExecuTorch" 2>/dev/null || true
{
 echo 'ExecuTorch v1.6.0'; git rev-parse HEAD; echo 'NDK:'; cat "$ANDROID_NDK/source.properties"; python -m pip show torch executorch cmake | grep -E '^(Name|Version):';
} > "$OUT/build-info.txt"
(cd "$OUT" && sha256sum llama_main *.sh $(if [[ -f libc++_shared.so ]]; then echo libc++_shared.so; fi) > SHA256SUMS)
