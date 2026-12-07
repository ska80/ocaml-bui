# BUI for OCaml 5

Build a user interface with BUI v0.6.0, the toolkit drawn from Blender. A first-class module is a
module you can pass as a value. These bindings use first-class modules for widgets and OCaml types
for their input and output.

The bindings cover layouts such as grids and scroll views, and controls such as tabs, list views,
color swatches, and text inputs. Version 1.0 supports one window at a time on Linux/X11. Use
`Offscreen` to draw without a display.

Use Dune 3.25.0 or later on `PATH`. Dune reads `dune.lock` to build OCaml 5.5.2 and the project
dependencies. The binding supports newer OCaml 5 releases as well.

- [Build the C kit and the OCaml bindings](docs/build.md)
- [Read the 1.0 support scope and known limits](docs/design.md#release-scope)
- [Read the design and ownership rules](docs/design.md)
- [Keep widget identity as lists change](docs/identity.md)
- [Find widgets and their parameters](docs/widgets.md)
- [Run and adapt the examples](docs/examples.md)
- [Measure offscreen updates and rendering](docs/benchmarks.md)

## License

The OCaml bindings use the [GNU General Public License, version 3 or later](LICENSE).  [BUI v0.6.0
uses the same license](https://github.com/ppmpreetham/BUI/tree/v0.6.0#45-license-and-credits).
Review BUI's license and third-party notices before you distribute a program that includes BUI.
