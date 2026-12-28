# slither

URLs for Rattle programs, by the [WHATWG URL Standard](https://url.spec.whatwg.org/): read alone or against a base, taken apart, changed and written, with their
hosts, origins, percent-encoding and query strings. Browsers follow the same standard.

```rattle
use slither::{Host, Url, UrlError, form};

/// The address to ask for the next page, from a link in the answer for this one. None if the link leaves the site, so that a token
/// meant for it goes nowhere else.
fn next_page(page: &Url, link: &str) -> Result<Option<String>, UrlError> {
    let next = page.join(link)?;
    if !next.same_origin(page) {
        return Ok(None);
    }
    Ok(Some(next.without_fragment()))
}
```

## Interface

```rattle
#[derive(Clone, Debug, PartialEq, Eq, Drop)]
pub struct Url;                                                    // Display writes it, always in ASCII
impl Url {
    pub fn parse(text: &str) -> Result<Url, UrlError>;
    pub fn join(&self, reference: &str) -> Result<Url, UrlError>;

    pub fn scheme(&self) -> &str;                                  // in lowercase, without ":"
    pub fn username(&self) -> &str;                                // "" if there is none; percent-encoded, as are those below
    pub fn password(&self) -> &str;
    pub fn host(&self) -> Option<&Host>;
    pub fn port(&self) -> Option<u16>;                             // None for the scheme's default
    pub fn port_or_default(&self) -> Option<u16>;
    pub fn path(&self) -> &str;
    pub fn query(&self) -> Option<&str>;
    pub fn fragment(&self) -> Option<&str>;
    pub fn has_credentials(&self) -> bool;                         // a user name or a password
    pub fn has_opaque_path(&self) -> bool;                         // as in mailto:a@b.example
    pub fn is_special(&self) -> bool;                              // http, https, ws, wss, ftp, file
    pub fn origin(&self) -> Option<Origin>;
    pub fn same_origin(&self, other: &Url) -> bool;
    pub fn without_fragment(&self) -> String;
    pub fn to_unix_path(&self) -> Result<Vec<u8>, UrlError>;

    pub fn set_scheme(&mut self, scheme: &str) -> Result<(), UrlError>;
    pub fn set_username(&mut self, username: &str) -> Result<(), UrlError>;
    pub fn set_password(&mut self, password: &str) -> Result<(), UrlError>;
    pub fn set_host(&mut self, host: &str) -> Result<(), UrlError>;
    pub fn set_port(&mut self, port: Option<u16>) -> Result<(), UrlError>;
    pub fn set_path(&mut self, path: &str) -> Result<(), UrlError>;
    pub fn push_segment(&mut self, text: &str) -> Result<(), UrlError>;
    pub fn set_query(&mut self, query: Option<&str>);
    pub fn set_fragment(&mut self, fragment: Option<&str>);
}

pub fn default_port(scheme: &str) -> Option<u16>;

#[derive(Clone, Debug, PartialEq, Eq, Drop)]
pub enum Host { Domain(String), Ipv4(Ipv4Addr), Ipv6(Ipv6Addr), Opaque(String), Empty }     // Display; the addresses are std::net's
impl Host {
    pub fn parse(text: &str) -> Result<Host, UrlError>;
    pub fn to_unicode(&self) -> String;
}

#[derive(Clone, Debug, PartialEq, Eq, Drop)]
pub struct Origin;                                                 // Display: https://example.com:8443
impl Origin {
    pub fn scheme(&self) -> &str;
    pub fn host(&self) -> &Host;
    pub fn port(&self) -> Option<u16>;
    pub fn port_or_default(&self) -> Option<u16>;
}

pub mod percent {
    #[derive(Clone, Copy, Debug, PartialEq, Eq)]
    pub enum Set { Control, Fragment, Query, SpecialQuery, Path, Userinfo, Component }
    pub fn encode(text: &[u8], set: Set) -> String;
    pub fn decode(text: &[u8]) -> Vec<u8>;
}

pub mod form {                                                     // application/x-www-form-urlencoded
    pub fn parse(text: &[u8]) -> Vec<(String, String)>;
    pub fn write(pairs: &[(String, String)]) -> String;
}

pub mod web {                                                      // the setters of the web's URL class
    pub fn set_protocol(url: &mut Url, value: &str) -> bool;
    pub fn set_username(url: &mut Url, value: &str);
    // set_password, set_host, set_hostname, set_port, set_pathname, set_search, set_hash: the same
}

#[derive(Clone, Copy, Debug, PartialEq, Eq)]
pub enum UrlError {                                                // Display, std::error::Error; never holds any of the text
    NoBase, InvalidScheme, MissingHost, ForbiddenHostCharacter, HostNotUtf8, InvalidDomain(forktongue::IdnaError), InvalidIpv4,
    InvalidIpv6, InvalidPort, CredentialsWithoutHost, DotSegment, NotAllowed, NotAFile,
}
```

## Which hosts to let through

Decide on what slither gives, never on the text that came in, and then use the URL that slither wrote:

```rattle
/// The URL, if it leads to good.example or a host under it by https.
fn may_fetch(text: &str) -> Option<Url> {
    let url = Url::parse(text).ok()?;
    if url.scheme() != "https" || url.has_credentials() || url.port().is_some() {
        return None;
    }
    let is_ours = match url.host() {
        Some(Host::Domain(name)) => name == "good.example" || name.ends_with(".good.example"),
        _ => false,
    };
    if is_ours { Some(url) } else { None }
}
```

The text shows little of where a URL leads:

| Text | What it is |
|---|---|
| `http://good.example@evil.example/` | Host `evil.example`, with a user name |
| `http://evil.example\.good.example/` | Host `evil.example`: `\` is `/` in the special schemes |
| `//evil.example`, `/\evil.example`, `\\evil.example`, or `/` and `/evil.example` with a tab between | Joined to an https URL, each has the host `evil.example`. So a reference that begins with `/` can leave the host |
| `https:evil.example` | Joined to an https URL, a path on the same host. Joined to an http URL, or alone, the host `evil.example` |
| `java`, a line break, `script:alert(1)` | Scheme `javascript`. Tabs and line breaks are dropped anywhere, spaces and control characters at both ends |
| `127.1`, `0x7f.1`, `2130706433`, `0177.0.0.1`, `127.0.0.1.`, `%31%32%37.1`, `１２７。0。0。1` | As hosts in a special scheme, all `Host::Ipv4` of 127.0.0.1. `256.1.1.1`, `1.2.3.4.5` and `a.1` are `InvalidIpv4` |
| `[::ffff:127.0.0.1]` | `Host::Ipv6`, though it leads to an IPv4 address: ask `to_ipv4_mapped` of it |
| `ex%61mple.com`, `ＥＸＡＭＰＬＥ.com` | Host `example.com` |
| `example.com.` | A host of its own, not equal to `example.com`, though DNS finds the same |
| `a..b`, `a_b`, `xn--a` | Domains. DNS need not have such names |
| `foo://127.1`, `foo://EXAMPLE.com` | `Host::Opaque`: with a scheme that is not special, a host is no address and keeps its capitals |
| `blob:https://good.example/x` | Its `origin()` is that of `https://good.example`, but its `host()` is `None`, and nothing is fetched from there. Look at the scheme too |

- Name the schemes that you let through, not those that you do not.
- Compare a domain whole, or its end with the dot, as above. `ends_with("good.example")` lets `evilgood.example` through.
- **A good name can lead to a bad address.** `localhost` is a domain here, and DNS can give 127.0.0.1 for any name. Only the program that connects can see that. Check again after each redirect.
- **Compare origins with `same_origin`.** `origin()` is `None` for `data:`, `file:` and every other URL that is the same site as no URL. So `a.origin() == b.origin()` holds for two of them.

## Which URLs are equal

Two are equal if they are written the same, with the fragment. Reading already lets go of some differences: the case of the scheme and of a domain, the default port, `.` and `..` with their
spellings `%2e`, and an empty path in the special schemes. **These stay different:** `/%7Eb` and `/~b`, `%2f` and `%2F`, `/a//b` and `/a/b`, `/` and `/?`, and the same names and values in another
order. If the fragment does not matter, compare `without_fragment()`.

What is written reads back as an equal URL, with one exception: `web::set_protocol` can change http to `file`, as the standard has it. `http://localhost/` then becomes `file://localhost/`, which is
read as `file:///`.

## Changing a URL

A change that is refused gives an error and leaves the URL as it was.

```rattle
/// `https://site.example/users/ann?tab=posts`
fn user_page(site: &Url, name: &str, tab: &str) -> Result<Url, UrlError> {
    let mut url = site.clone();
    url.set_path("/users/")?;
    url.push_segment(name)?;
    url.set_query(Some(&form::write(&[(String::from("tab"), String::from(tab))])));
    url.set_fragment(None);
    Ok(url)
}

/// The same address with another `page` in its query.
fn with_page(url: &Url, page: &str) -> Url {
    let mut pairs = form::parse(url.query().unwrap_or("").as_bytes());
    pairs.retain(|pair| pair.0 != "page");
    pairs.push((String::from("page"), String::from(page)));
    let mut changed = url.clone();
    changed.set_query(Some(&form::write(&pairs)));
    changed
}
```

**The setters take a part as it stands in a URL.** They encode what may not stand there, but a `%` stays: `set_password("p%40")` sets the password `p@`. Give plain text to
`percent::encode(text, Set::Component)` first. Two take plain text themselves: `push_segment`, and `form::write` for a query.

| | |
|---|---|
| `set_scheme` | `NotAllowed` between a special scheme and another, and between `file` and any other. Without a port, the URL gets the new scheme's default |
| `set_username`, `set_password`, `set_port` | `NotAllowed` for a URL without a host and for `file`. `""` and `None` take the part away, and are never refused |
| `set_host` | The host alone: `a.example:80` is `ForbiddenHostCharacter`. An IPv6 address is in brackets. `NotAllowed` if the path is opaque |
| `set_path` | Resolves `.` and `..`, so do not build its text from names of others: `/users/../admin` is `/admin`. `NotAllowed` if the path is opaque |
| `push_segment` | One segment of plain text, `/` in it encoded. `.` and `..` are `DotSegment`: in any spelling they would be resolved. **`""` leaves a path that ends in `/`**, so an empty name gives `/users/` above |
| `set_query`, `set_fragment` | Never refused. `None` takes the `?` or `#` away too |

The functions of `web` are for a program that gives scripts the web's `URL` class. They ignore a value that is wrong, drop tabs in it, and take `80abc` as port 80.

## Showing a URL

**`Display` and `Debug` write the password,** and queries often have secrets as well. For a log:

```rattle
fn for_a_log(url: &Url) -> String {
    let mut shown = url.clone();
    // Taking them away is never refused.
    let _ = shown.set_username("");
    let _ = shown.set_password("");
    shown.set_query(None);
    shown.set_fragment(None);
    shown.to_string()
}
```

**To a person,** show the host as `to_unicode` gives it: `bücher.example` for `xn--bcher-kva.example`. Names that look the same can be different hosts, so where trust hangs on it, show what `Display`
writes too. Do not decode a whole URL to show it: the text can then have line breaks, or look like another URL.

## Decoding

`percent::decode` replaces each `%` and two digits by their byte; any other `%` stays. Take a URL apart first, decode a part once, and do not read the result as a URL again: it can have `/`, `?` and 0, and
need not be UTF-8.

`form::parse` reads what most queries hold: `+` is a space, `a` alone has the value `""`, and bytes that are not UTF-8 become U+FFFD. Writing the pairs again can spell them in another way.

`to_unix_path` gives the path of a `file` URL as Unix has it: `/etc/a b` for `file:///etc/a%20b`, and `/C:/x` for `file:///C:/x`. It is `NotAFile` for another scheme or host, and for `%2F` and `%00`,
which no file's name can have. It does not say whether a program should open that file.

## Errors

| Error | When |
|---|---|
| `NoBase` | `parse` found no scheme: `a.example/x`. Or `join` was given something other than `#...` for a URL with an opaque path, such as `mailto:a@b.example` |
| `InvalidScheme` | `set_scheme` was given something other than a letter and then letters, digits, `+`, `-` and `.` |
| `MissingHost` | `http://`, `http://:80/`, or nothing is left of the host once it is mapped |
| `ForbiddenHostCharacter` | A space, `/`, `:`, `%`, `<` and others, also if they were percent-encoded |
| `HostNotUtf8` | `http://%ff/` |
| `InvalidDomain` | A domain that is not ASCII and is refused by [forktongue](https://github.com/jowharshamshiri/forktongue), which says why |
| `InvalidIpv4`, `InvalidIpv6` | The host ends in a number, or begins with `[`, and is no address |
| `InvalidPort` | Not a number up to 65535 |
| `CredentialsWithoutHost` | `http://a@/` |
| `DotSegment`, `NotAllowed`, `NotAFile` | See above |

## Limits

| | |
|---|---|
| Length of a URL | **None: bound it before you call.** 8,000 bytes are enough for most addresses, but not for `data:` URLs |
| Length written | At most 3 times what was given, but more for a host that is not ASCII |
| A label of a host that is not ASCII | 1,000 characters, and in Punycode 2,000 bytes: forktongue's. More is `InvalidDomain` |
| Time | Linear in the length. Measured on one machine with 27 kinds of long URLs of 1 MB: 0.3 to 8 ms, and with a host that is not ASCII up to 180 ms |
| `form::parse` | Two strings for each `&`, which take 48 bytes and what they hold: 1 MB of `a&a&a` makes half a million pairs, in 25 ms with writing them again |

## What is proved

`rack build` checks these claims, with Rattle toolchain 0.27.376.

- **Total:** every function ends and does not panic, for every input, `Display` of `Url`, `Host`, `Origin` and `UrlError` among them, so `to_string` never fails. That does not cover running out of memory.
- **In bounds:** every index, slice and sum.
- **Nothing beside their results:** the functions allocate, and read and write no file, clock or device (`specs/Allows.antt`). A crate that proves such a limit of itself can call them.

**Only tested:** what the functions compute. So also that a URL reads back as itself, that a refused change changes nothing, that `decode` undoes `encode` with `Set::Component`, and that `form::parse` undoes
`form::write`. The can's own tests have each row of the tables above, the examples of this page with odd input, and URLs made and changed at random. The repository's `conformance/` runs these files of
[web-platform-tests](https://github.com/web-platform-tests/wpt):

- `urltestdata.json`, all 987 cases, of which 468 have an origin
- `setters_tests.json`, all 284, with `web`
- `toascii.json` and `IdnaTestV2-removed.json`, all 107 hosts, in a URL and by two setters
- `percent-encoding.json`, all 8, in UTF-8
- `urlencoded-parser.any.js`, all 35 forms, and `urlsearchparams-stringifier.any.js`, 32 results, up to its steps with a URL

Rattle is experimental research software: a proof is checked by that toolchain, under the assumptions that the toolchain's proof report states. A program built with proofs off has only the tests.

## Standard

The [URL Standard](https://url.spec.whatwg.org/), as web-platform-tests at `6b199f22` has it, for UTF-8. It differs in this:

- It does not report validation errors, which do not stop the standard's parser.
- A host label over forktongue's limits is refused.
- `Url::set_scheme` refuses `file`, and the setters of `Url` take a whole value or none. Those of `web` are the standard's.

RFC 3986 reads some URLs in another way, and so do programs that follow it. That is why a program should send on the URL that slither wrote.

## What it does not do

- Relative URLs as values: a reference is text until it is joined.
- A `file` URL from a path.
- Encodings other than UTF-8 in queries.
- Public suffixes, and so which hosts are one site. DNS, and requests.
- `data:` URLs' contents: `path()` has them undecoded.

## Licence

Apache-2.0. `NOTICE` has the terms of the standard, whose algorithms slither follows. The test cases in the repository's `conformance/wpt/` are under the 3-Clause BSD licence and are not part of the can.
