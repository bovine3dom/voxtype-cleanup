#!/usr/bin/env bash
set -Eeuo pipefail

model_name='cleanup-1-q8_0.gguf'
model_url="${VOXTYPE_CLEANUP_MODEL_URL:-https://huggingface.co/spokenly/cleanup-1-gguf/resolve/main/$model_name}"
script_dir="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
cache_dir="${XDG_CACHE_HOME:-$HOME/.cache}/voxtype-cleanup"
llama_bin="${VOXTYPE_LLAMA_BIN:-llama-completion}"
llama_stderr=/dev/null
if [[ "${VOXTYPE_CLEANUP_DEBUG:-0}" == 1 ]]; then
    llama_stderr=/dev/stderr
fi

if ! command -v "$llama_bin" >/dev/null 2>&1; then
    printf 'voxtype-cleanup: %s is required; install llama.cpp first.\n' "$llama_bin" >&2
    exit 127
fi

input="$(</dev/stdin)"
if [[ -z "${input//[[:space:]]/}" ]]; then
    exit 0
fi

model_path="${VOXTYPE_CLEANUP_MODEL:-$cache_dir/$model_name}"
if [[ -z "${VOXTYPE_CLEANUP_MODEL:-}" && -s "$script_dir/$model_name" ]]; then
    model_path="$script_dir/$model_name"
fi

download_tmp=''
prompt_file=''
cleanup() {
    [[ -z "$download_tmp" ]] || rm -f -- "$download_tmp"
    [[ -z "$prompt_file" ]] || rm -f -- "$prompt_file"
}
trap cleanup EXIT

if [[ ! -s "$model_path" ]]; then
    if ! command -v curl >/dev/null 2>&1; then
        printf 'voxtype-cleanup: curl is required to download the model.\n' >&2
        exit 127
    fi
    mkdir -p -- "$(dirname -- "$model_path")"
    download_tmp="$(mktemp "${model_path}.part.XXXXXX")"
    printf 'voxtype-cleanup: downloading Cleanup 1 model (~640 MB)...\n' >&2
    curl --fail --location --retry 3 --silent --show-error \
        --output "$download_tmp" "$model_url"
    if [[ ! -s "$download_tmp" ]]; then
        printf 'voxtype-cleanup: model download was empty.\n' >&2
        exit 1
    fi
    mv -- "$download_tmp" "$model_path"
    download_tmp=''
fi

prompt_file="$(mktemp "${TMPDIR:-/tmp}/voxtype-cleanup.XXXXXX")"
printf 'text: %s\nout:' "$input" > "$prompt_file"

if ! output="$("$llama_bin" \
    --model "$model_path" \
    --ctx-size 4096 \
    --predict 256 \
    --temp 0 \
    --no-conversation \
    --no-display-prompt \
    --file "$prompt_file" 2>"$llama_stderr")"; then
    printf 'voxtype-cleanup: llama.cpp failed to process the transcription.\n' >&2
    exit 1
fi

# llama-completion may include this stop marker in its output.
output=${output%"[end of text]"}
output="$(printf '%s' "$output" | sed -E 's/^[[:space:]]+//; s/[[:space:]]+$//')"
if [[ -z "$output" ]]; then
    printf 'voxtype-cleanup: model returned empty output.\n' >&2
    exit 1
fi

printf '%s\n' "$output"
