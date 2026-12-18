# Gandr application

This is the minimal source-backed Gandr starter. Its build configuration is
ordinary Goose, and its page is GSX with a signal, derived value and imported
helper.

```sh
gandr check .
gandr build .
gandr dev .
```

The scaffold contains no generated output. `build/` is created by the first
check or build and can be removed safely.
