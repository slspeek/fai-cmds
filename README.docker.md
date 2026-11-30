# With Docker

Build the image:
```
docker build -t fai-builder .
```

Start the container:
```
docker run --rm --privileged -it -v $(pwd):/opt/fai-cmds -v $(pwd)/../fai:/opt/fai -v $(pwd)/build/logs:/var/log/fai -v/tmp:/tmp fai-builder
```

Then run the usual make commands, e.g.
```
make build/fai-cd.iso
```

