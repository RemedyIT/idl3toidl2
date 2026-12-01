# idl3toidl2

A RIDL backend that converts IDL3 / IDL3+ (CORBA Component Model) declarations
into plain IDL2 using the *equivalent IDL* mapping of the OMG CORBA Component
Model specification.

The backend registers as `:idl3toidl2`. Classic IDL is written back unchanged
in meaning; CCM declarations are replaced by their equivalent IDL:

| IDL3 / IDL3+                      | Equivalent IDL2                                                                 |
|-----------------------------------|---------------------------------------------------------------------------------|
| `component C : B supports I`      | `interface C : B, I` (`Components::CCMObject` when there is no base)            |
| `provides I f`                    | `I provide_f()`                                                                 |
| `uses I r`                        | `connect_r`, `disconnect_r`, `get_connection_r`                                 |
| `uses multiple I r`               | `rConnection` struct, `rConnections` sequence, `connect_r` returning a `Cookie`, `disconnect_r(in Cookie)`, `get_connections_r` |
| `emits E e`                       | `connect_e(in EConsumer)`, `disconnect_e()`                                     |
| `publishes E p`                   | `subscribe_p(in EConsumer)` returning a `Cookie`, `unsubscribe_p(in Cookie)`    |
| `consumes E c`                    | `EConsumer get_consumer_c()`                                                    |
| `eventtype E`                     | `valuetype E : Components::EventBase` and `interface EConsumer : Components::EventConsumerBase { void push_E(in E the_e); }` (a derived eventtype's consumer derives from the base eventtype's consumer) |
| `home H manages C [primarykey K]` | `HExplicit`, `HImplicit` and `interface H : HExplicit, HImplicit`; factories add `Components::CreateFailure`, finders add `Components::FinderFailure` |
| `porttype` / `port` / `mirrorport`| the porttype's facets, receptacles and attributes expanded into the component, named `<port>_<name>`; a mirror port swaps facets and receptacles |
| `connector`                       | mapped like a component                                                         |
| `module M<...>` instantiations    | the instantiated module; template module definitions are not written            |

Lightweight CCM (CIAOX11) allows facets and receptacles of a `local` interface.
These cannot be part of the equivalent interface, which is remote, so they are
written as a comment. A home member that clashes with an implicit home
operation (`create`, and with a primary key also `find_by_primary_key`,
`remove`, `get_primary_key`) is rejected with an error, because the equivalent
`<home>` interface would inherit both.

The output includes `<Components.idl>` when CCM constructs were converted. It
needs a Components module that declares the full CCM types (`CCMObject`,
`CCMHome`, `KeylessCCMHome`, `EventBase`, `EventConsumerBase`, `Cookie` and
the CCM exceptions). The CIAOX11 `Components.idl` is empty, because CIAOX11
maps IDL3 directly to C++, so point the include path at a full CCM
`Components.idl`. `test/support/Components.idl` is a minimal version, used only
by the tests.

Not carried over: IDL4 annotations (IDL2 has none). IDL4 types (`int8`,
`map`, `bitset` and so on) are written in IDL4 syntax. `#pragma prefix`,
`#pragma ID` and `#pragma version` are written so repository ids stay the same.

## Requirements

- Ruby supported by the RIDL master branch
- RIDL master

## Setup

```sh
bin/setup
git clone https://github.com/RemedyIT/ridl.git _ridl
export RUBYLIB="$PWD/_ridl/lib:$PWD/lib${RUBYLIB:+:$RUBYLIB}"
```

## Usage

With `ridlc` (the RIDL gem's `ridlc`, or `ruby -e "require 'ridl/ridl'; IDL.run"`
from a checkout; the checkout's `bin/ridlc` always selects the `:test` backend):

```sh
ridlc :idl3toidl2 -I path/to/ccm -o worker_IDL2.idl examples/worker.idl
```

Backend options:

- `-Wb,include_suffix=SUFFIX` rewrites `#include "x.idl"` into
  `#include "xSUFFIX.idl"`, for example `_IDL2`, so a converted file includes
  the converted versions of its includes.
- `-Wb,components_include=FILE` sets the include written for CCM constructs.
  The default is `Components.idl`.
- `--no-components-include` writes no include for the Components module.

The standalone script does the same without `ridlc`:

```sh
bundle exec ruby script/idl3toidl2.rb [-I DIR] [--include-suffix=_IDL2] examples/worker.idl [worker_IDL2.idl]
```

## Test

```sh
bundle exec rake test
```

- `test/test_golden.rb` converts every IDL file under `test/fixtures` and
  compares the result with the file at the same relative path under
  `test/golden`. Regenerate the goldens with
  `bundle exec ruby script/update_golden.rb`.
- `test/test_reparse.rb` parses every generated file again with RIDL, using
  `test/support/Components.idl`. It fails if any IDL3 construct is left, and it
  checks the main mappings (component, porttype multiplex receptacle, home,
  eventtype and consumer).
- `test/test_errors.rb` covers input that has no valid equivalent IDL.

The backend was also checked against the CIAOX11 test and example IDL. Every
file that RIDL could parse with the available include paths (418 of 532; the
rest include IDL generated during a build) was converted, and every result
parsed again as pure IDL2.

## Known RIDL issues found while testing

- Constant expressions with an octet-sized literal operand (for example
  `3 + 4`) and nested operations (`a + b * c`) fail in
  `Expression::Operation` (`suite_sign` / `set_type`).
- Escaped character literals such as `'\t'` fail to narrow to `char`.
- Expanding a porttype drops `multiple` from `uses multiple` ports. The backend
  works around this by looking up the porttype's own port.
