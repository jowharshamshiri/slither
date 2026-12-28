# Working on slither

| Folder | Holds |
|---|---|
| `rack.toml.wstemplate` | The can's name, toolchain, description and needs. Each commit writes `rack.toml` from it, with the commit's version: change this file, not `rack.toml` |
| `rack.toml` | The can's manifest. `rack lock` writes `MODULE.bazel` and `BUILD.bazel` from it |
| `src/`, `specs/`, `proofs/` | The can's source, what its contracts say, and their proofs |
| `conformance/` | Files of web-platform-tests, pinned by hash, and the program that runs their cases and times long inputs |
| `limits/` | A crate that proves that it only allocates, and calls every public function of slither |
| `tools/` | `bazel.sh`, which builds those programs from this repository, and `mutants.sh`, which breaks the can in many places and checks that a test finds each |

You need rack, the project tool of RattleRack, and its toolchain 0.27.376. Before a change is done:

```sh
rack lock && rack test        # every proof, and the tests
conformance/run.sh            # the standard's cases
(cd limits && ../tools/bazel.sh build //:limits)   # callers can prove their limits
tools/mutants.sh /tmp/slither-mutants              # the tests find defects
```

The can holds the first three rows, `README.md`, `LICENSE` and `NOTICE`: `rack can list` shows what is in it.
