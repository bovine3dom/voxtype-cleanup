clean up transcribed text in a bunch of european languages from stdin using spokenly cleanup-1-gguf

usage

```bash
$ echo "hello um yes this is a test" | ./voxtype-cleanup.sh
Hello, yes this is a test.
```


suggested use with voxtype

```toml
[output.post_process]
command = "/home/olie/projects/voxtype-cleanup/voxtype-cleanup.sh"
timeout_ms = 30000
trim = true
fallback_on_empty = true
```
