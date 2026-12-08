(* Minimal consumer for revisions that predate installed_consumer.ml. *)
open Bui

let () =
  assert (version () = "0.6.0");
  let root = Widget.button ~text:"Installed BUI" ~on_click:() () in
  Offscreen.with_view ~width:160 ~height:80 ~init:0
    ~update:(fun count () -> App.Continue (count + 1))
    root
    (fun view ->
      assert (Bytes.length (Offscreen.rgb view) = 160 * 80 * 3);
      Offscreen.click view ~x:10 ~y:10;
      assert (Offscreen.model view = 1));
  print_endline "Installed BUI legacy consumer passed"
