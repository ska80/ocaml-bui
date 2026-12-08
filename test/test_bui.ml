open Bui

let expect_invalid f =
  match f () with
  | exception Invalid_argument _ -> ()
  | _ -> failwith "Expected Invalid_argument"

let with_view init update view f =
  Offscreen.with_view ~width:160 ~height:80 ~init ~update view f

let keep model _ = App.Continue model

let click t = Offscreen.click t ~x:10 ~y:10

let button () = Widget.button ~text:"Click" ~on_click:() ()

let test_raster () =
  assert (String.equal (version ()) "0.6.0");
  with_view () keep
    (Widget.label (Value.const "OCaml 5"))
    (fun t ->
      assert (Offscreen.render t > 0);
      assert (Offscreen.render t = 0);
      let a = Offscreen.rgb t and b = Offscreen.rgb t in
      assert (Bytes.length a = 160 * 80 * 3);
      assert (Bytes.equal a b);
      assert (Bytes.exists (( <> ) (Bytes.get a 0)) a);
      Bytes.set a 0 (Char.chr ((Char.code (Bytes.get a 0) + 1) mod 256));
      assert (Bytes.equal b (Offscreen.rgb t)))

let test_messages_and_refresh () =
  let module Add : Element with type model = int and type msg = unit = struct
    type model = int

    type msg = unit

    let spec = spec (button ())
  end
  in
  let reads = ref 0 in
  let fraction =
    Value.from_model (fun n ->
        incr reads;
        float_of_int n /. 2.)
  in
  let view =
    Widget.column ~spacing:0
      [ (module Add); Widget.progress fraction; (module Add) ]
  in
  let crop_progress pixels = Bytes.sub pixels (22 * 160 * 3) (14 * 160 * 3) in
  with_view 0
    (fun n () -> App.Continue (n + 1))
    view
    (fun t ->
      let before = crop_progress (Offscreen.rgb t) in
      assert (!reads = 1);
      ignore (Offscreen.render t);
      assert (!reads = 1);
      Gc.full_major ();
      click t;
      assert (Offscreen.model t = 1);
      assert (not (Bytes.equal before (crop_progress (Offscreen.rgb t))));
      Offscreen.click t ~x:10 ~y:48;
      assert (Offscreen.model t = 2);
      assert (!reads = 3))

let test_checkbox () =
  let checkbox value =
    Widget.checkbox ~label:"Show" ~value ~on_change:Fun.id ()
  in
  let payloads = ref [] in
  let update model bit =
    payloads := bit :: !payloads;
    App.Continue model
  in
  (* Reject the edit by returning the same model, twice. *)
  with_view false update
    (checkbox (Value.from_model Fun.id))
    (fun t ->
      click t;
      click t;
      assert (!payloads = [ true; true ]));
  payloads := [];
  with_view false update
    (checkbox (Value.const false))
    (fun t ->
      click t;
      click t;
      assert (!payloads = [ false; true ]))

let test_slider () =
  let slider =
    Widget.slider ~label:"Amount" ~min:0. ~max:1.
      ~value:(Value.from_model Fun.id) ~on_change:Fun.id ()
  in
  with_view 0.25
    (fun _ v -> App.Continue v)
    slider
    (fun t ->
      Offscreen.drag t ~from:(24, 12) ~to_:(112, 12);
      let v = Offscreen.model t in
      assert (0.25 < v && v <= 1.))

let test_grid () =
  let button i = Widget.button ~text:(string_of_int i) ~on_click:i () in
  let view = Widget.grid ~columns:2 [ button 1; button 2; button 3 ] in
  let update model msg = App.Continue (msg :: model) in
  with_view [] update view (fun t ->
      Offscreen.click t ~x:10 ~y:10;
      Offscreen.click t ~x:110 ~y:10;
      Offscreen.click t ~x:110 ~y:34;
      (* Empty cell in the last row. *)
      Offscreen.click t ~x:10 ~y:34;
      assert (List.rev (Offscreen.model t) = [ 1; 2; 3 ]));
  expect_invalid (fun () -> Widget.grid ~columns:0 []);
  expect_invalid (fun () -> Widget.grid ~columns:4097 [])

let test_scroll () =
  let child =
    Widget.column ~spacing:0
      (List.init 8 (fun i ->
           Widget.button ~text:(Printf.sprintf "Row %d" i) ~on_click:(`Row i) ()))
  in
  let view =
    Widget.column ~spacing:0
      [
        Widget.scroll ~height_units:2 child;
        Widget.button ~text:"Footer" ~on_click:`Footer ();
      ]
  in
  with_view []
    (fun model msg -> App.Continue (msg :: model))
    view
    (fun t ->
      let before = Offscreen.rgb t in
      Offscreen.scroll t ~x:10 ~y:10 (Notches 1);
      let after = Offscreen.rgb t in
      assert (not (Bytes.equal before after));
      let below_viewport pixels =
        Bytes.sub pixels (44 * 160 * 3) (36 * 160 * 3)
      in
      assert (Bytes.equal (below_viewport before) (below_viewport after));
      assert (Offscreen.model t = []);
      click t;
      Offscreen.click t ~x:10 ~y:50;
      Offscreen.click t ~x:10 ~y:68;
      expect_invalid (fun () -> Offscreen.scroll t ~x:(-1) ~y:10 (Notches 1));
      expect_invalid (fun () ->
          Offscreen.scroll t ~x:10 ~y:10 (Notches min_int));
      expect_invalid (fun () -> Offscreen.scroll t ~x:10 ~y:10 (Pixels nan));
      Offscreen.scroll t ~x:10 ~y:10 (Pixels (-4096.));
      (* Two half-pixel steps move the last pixel of row 0 past the pointer. *)
      for _ = 1 to 2 do
        Offscreen.scroll t ~x:10 ~y:19 (Pixels 0.5);
        Offscreen.click t ~x:10 ~y:19
      done;
      (* A click below the thumb jumps to the end without clicking a row. *)
      Offscreen.click t ~x:155 ~y:35;
      click t;
      assert (
        List.rev (Offscreen.model t)
        = [ `Row 2; `Footer; `Row 0; `Row 1; `Row 6 ]));
  expect_invalid (fun () -> Widget.scroll ~height_units:0 child);
  expect_invalid (fun () -> Widget.scroll ~height_units:4097 child)

let test_nested_scroll () =
  let row label msg = Widget.button ~text:label ~on_click:msg () in
  let inner =
    Widget.scroll ~height_units:2
      (Widget.column ~spacing:0 (List.init 4 (fun i -> row "Inner" (`Inner i))))
  in
  let outer =
    Widget.scroll ~height_units:3
      (Widget.column ~spacing:0
         (inner :: List.init 4 (fun i -> row "Outer" (`Outer i))))
  in
  with_view []
    (fun model msg -> App.Continue (msg :: model))
    (Widget.column [ outer ])
    (fun t ->
      let scroll_and_click notches =
        Offscreen.scroll t ~x:10 ~y:10 (Notches notches);
        click t
      in
      scroll_and_click 1;
      scroll_and_click 1;
      scroll_and_click (-1);
      scroll_and_click (-1);
      assert (
        List.rev (Offscreen.model t)
        = [ `Inner 2; `Outer 0; `Inner 2; `Inner 0 ]))

let test_enabled () =
  let view =
    Widget.column ~spacing:0
      [
        Widget.button ~text:"Disable" ~on_click:`Disable ();
        Widget.button ~text:"Enabled" ~enabled:(Value.from_model fst)
          ~on_click:`Click ();
      ]
  in
  let update (enabled, clicks) = function
    | `Disable -> App.Continue (false, clicks)
    | `Click -> App.Continue (enabled, clicks + 1)
  in
  with_view (true, 0) update view (fun t ->
      Offscreen.click t ~x:10 ~y:30;
      assert (Offscreen.model t = (true, 1));
      click t;
      Offscreen.click t ~x:10 ~y:30;
      assert (Offscreen.model t = (false, 1)))

let test_lifetime () =
  let view = button () in
  let escaped = with_view () keep view Fun.id in
  expect_invalid (fun () -> Offscreen.model escaped);
  with_view () keep view (fun t ->
      expect_invalid (fun () -> with_view () keep view ignore);
      Domain.join
        (Domain.spawn (fun () -> expect_invalid (fun () -> Offscreen.model t)));
      let rejected = ref false in
      Thread.join
        (Thread.create
           (fun () ->
             match Offscreen.model t with
             | exception Invalid_argument _ -> rejected := true
             | _ -> ())
           ());
      assert !rejected;
      expect_invalid (fun () -> Offscreen.click t ~x:(-1) ~y:0);
      expect_invalid (fun () -> Offscreen.move_pointer t ~x:(-1) ~y:0);
      expect_invalid (fun () -> Offscreen.context_menu t ~x:0 ~y:(-1));
      click t);
  with_view ()
    (fun () () -> App.Quit)
    view
    (fun t ->
      click t;
      expect_invalid (fun () -> click t);
      expect_invalid (fun () -> Offscreen.move_pointer t ~x:10 ~y:10);
      expect_invalid (fun () -> Offscreen.context_menu t ~x:10 ~y:10));
  with_view ()
    (fun () () -> raise Exit)
    view
    (fun t ->
      (match click t with
      | exception Exit -> ()
      | _ -> failwith "Expected Exit");
      expect_invalid (fun () -> Offscreen.rgb t));
  let during_update = ref (fun () -> ()) in
  let update () () =
    !during_update ();
    App.Continue ()
  in
  with_view () update view (fun t ->
      (during_update := fun () -> expect_invalid (fun () -> Offscreen.rgb t));
      click t;
      (during_update := fun () -> ());
      assert (Offscreen.model t = ()))

let test_validation_and_cleanup () =
  expect_invalid (fun () ->
      Widget.slider ~label:"Invalid" ~min:0. ~max:infinity
        ~value:(Value.const 0.) ~on_change:Fun.id ());
  let view = button () in
  expect_invalid (fun () ->
      with_view () keep
        (Widget.column [ view; Widget.label (Value.const "a\000b") ])
        ignore);
  expect_invalid (fun () ->
      with_view () keep (Widget.progress (Value.const nan)) ignore);
  (match
     App.run ~title:"No display" ~width:160 ~height:80 ~init:() ~update:keep
       view
   with
  | exception Failure s ->
      assert (String.starts_with ~prefix:"Bui: No native display" s)
  | () -> failwith "Expected a missing native display");
  with_view () keep view (fun t -> assert (Offscreen.render t > 0))

let () =
  test_raster ();
  test_messages_and_refresh ();
  test_checkbox ();
  test_slider ();
  test_grid ();
  test_scroll ();
  test_nested_scroll ();
  test_enabled ();
  test_lifetime ();
  test_validation_and_cleanup ();
  print_endline "BUI headless tests passed"
