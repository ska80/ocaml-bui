# Examples

Follow the [build guide](build.md) before you run an example. Use the same repository root and the
same shell paths. If you run inside a Wayland session and use XWayland, set `BUI_WINDOW_BACKEND=x11`
to select the tested window host.

## Create a label and button

Run [`examples/hello.ml`](../examples/hello.ml). It mounts a column with a label above a button. The
button sends `Close` to the update function. `App.Quit` closes the window.

```sh
opam exec -- dune exec ./examples/hello.exe
```

```ocaml
open Bui

type message = Close

let view : (unit, message) element =
  Widget.column ~padding:12 ~spacing:8
    [ Widget.label (Value.const "Hello from OCaml 5!");
      Widget.button ~text:"Close" ~on_click:Close () ]

let () =
  App.run ~title:"BUI hello" ~width:320 ~height:100 ~init:()
    ~update:(fun () Close -> App.Quit) view
```

## Compose a dashboard

Run [`examples/dashboard.ml`](../examples/dashboard.ml) to use a layout with more widgets. The two
buttons in the row change the counter. Clear the checkbox to disable the slider. Drag the slider to
set the progress fraction.

```sh
BUI_WINDOW_BACKEND=x11 opam exec -- dune exec ./examples/dashboard.exe
```

The dashboard defines `Controls` as an `Element`. `state` and `message` are the types of the
dashboard model and its messages. Put `(module Controls)` in the same list as built-in elements. Use
`Bui.spec` to get the description inside a built-in element for your own module.

```ocaml
module Controls : Bui.Element with type model = state and type msg = message = struct
  type model = state
  type msg = message

  let spec =
    Bui.spec
      (Bui.Widget.box ~padding:10 ~spacing:6
         [ Bui.Widget.checkbox ~label:"Enable slider"
             ~value:(Bui.Value.from_model (fun m -> m.enabled))
             ~on_change:(fun enabled -> Enable enabled) ();
           Bui.Widget.slider ~label:"Amount" ~min:0. ~max:100.
             ~value:(Bui.Value.from_model (fun m -> m.amount))
             ~enabled:(Bui.Value.from_model (fun m -> m.enabled))
             ~on_change:(fun amount -> Set_amount amount) ();
           Bui.Widget.progress (Bui.Value.from_model (fun m -> m.amount /. 100.)) ])
end
```

The update branch for `Set_amount` returns `App.Continue { model with amount }`. This changes both
the slider value and the progress fraction. `~gpu:true` requests a GPU for the window. If BUI cannot
use one, it still draws on the CPU.

## Draw without a display

The dashboard also writes a PPM image, a file that holds raw color pixels. This mode uses
`Offscreen.with_view` in place of `App.run`. It uses the same tree and initial model.

```sh
opam exec -- dune exec ./examples/dashboard.exe -- --ppm dashboard.ppm
```

`Offscreen.rgb` returns red, green, and blue bytes for each pixel. The example writes a PPM header
before the bytes. For input tests on a raster, use `Offscreen.click` or `Offscreen.drag`. See
[`test/test_bui.ml`](../test/test_bui.ml) for tests that read the new model after input.
