# Conformance

`run.sh` runs slither on the cases below, read from the unchanged files, and fails if one gives another result. Then it times 30 long inputs, and fails if one of 1 MB takes over a
second. It needs an installed Rattle toolchain 0.27.376, and `rack lock` run once in the repository.

All files are from [web-platform-tests](https://github.com/web-platform-tests/wpt) at `6b199f22bf686136202e5c769181b37d5eff4fea`, folder `url/`, under `wpt/LICENSE.md`. `SHA256SUMS` pins each.

| File | Cases run | How |
|---|---|---|
| `resources/urltestdata.json` | all: 987 | Every part that a case names is compared, the origin in 468. The 682 that are URLs are also written and read back |
| `resources/setters_tests.json` | all: 284 | By the functions of `web`, and `href` by `Url::parse` |
| `resources/toascii.json` | all: 87 | As `toascii.window.js` does it: in a URL, and by the setters of `host` and `hostname` |
| `resources/IdnaTestV2-removed.json` | all: 20 | The same |
| `resources/percent-encoding.json` | all: 8, their UTF-8 | In a query and in a fragment |
| `urlencoded-parser.any.js` | its table: 35 | By `form::parse` |
| `urlsearchparams-stringifier.any.js` | 32 results | Its steps, by `form`, up to those that have a URL |

Left out, and why:

- **`resources/urltestdata-javascript-only.json`,** 3 cases: they have lone surrogates, which no `&str` can hold.
- **`resources/IdnaTestV2.json`:** it is made from Unicode's IdnaTestV2.txt, which [forktongue](https://github.com/jowharshamshiri/forktongue) runs whole.
- **The columns of `percent-encoding.json` for other encodings.** slither writes UTF-8 only.
- **The other scripts in `url/`:** they test the objects `URL`, `URLSearchParams`, `a` and `area`.

None of this folder is part of the can.
