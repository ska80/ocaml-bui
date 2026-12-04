open Bui

let icon name =
  match Icon.of_name name with
  | Some icon -> icon
  | None -> failwith ("Expected a BUI icon named " ^ name)

let test_lookup () =
  ignore (icon "ADD");
  List.iter
    (fun name -> assert (Option.is_none (Icon.of_name name)))
    [ ""; "add"; "BUI_UNKNOWN_ICON"; "ADD\000suffix" ];
  Domain.join
    (Domain.spawn (fun () ->
         match Icon.of_name "ADD" with
         | exception Invalid_argument _ -> ()
         | _ -> failwith "Expected the icon lookup to reject the worker domain"))

let with_view init update view use =
  Offscreen.with_view ~width:160 ~height:60 ~init ~update view use

let snapshot view =
  with_view () (fun () _ -> App.Continue ()) view Offscreen.rgb

let test_render () =
  let plain_label = snapshot (Widget.label (Value.const "")) in
  let icon_label =
    snapshot (Widget.label ~icon:(icon "FILE_TEXT") (Value.const ""))
  in
  assert (not (Bytes.equal plain_label icon_label));
  let plain_button = snapshot (Widget.button ~text:"" ~on_click:() ()) in
  let button = Widget.button ~icon:(icon "ADD") ~text:"" ~on_click:() () in
  with_view 0
    (fun clicks () -> App.Continue (clicks + 1))
    button
    (fun t ->
      assert (not (Bytes.equal plain_button (Offscreen.rgb t)));
      Offscreen.click t ~x:80 ~y:10;
      assert (Offscreen.model t = 1))

let () =
  test_lookup ();
  test_render ();
  print_endline "BUI icon tests passed"
