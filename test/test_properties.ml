open Bui
module Gen = QCheck2.Gen
module Print = QCheck2.Print
module Test = QCheck2.Test

let with_view init update view use =
  Offscreen.with_view ~width:160 ~height:100 ~init ~update view use

let click t = Offscreen.click t ~x:12 ~y:12

let choose values = Gen.oneof (List.map Gen.return values)

let check_equal context print expected actual =
  if expected <> actual then
    Test.fail_reportf "%s\nExpected: %s\nObserved: %s" context (print expected)
      (print actual)

type edit = Insert of string list | Erase_last | Break_line | Indent

type text_message = Edited of string | Submitted of string

let edit_gen =
  (* Each token is one standalone character, so erasing one token is
     independent of BUI's UTF-8 byte offsets. *)
  let character = choose [ "a"; "Z"; "é"; "界"; "🙂" ] in
  Gen.list_size (Gen.int_range 1 4) character
  |> Gen.option ~ratio:0.75
  |> Gen.map (function
    | Some characters -> Insert characters
    | None -> Erase_last)

let render_characters reversed = String.concat "" (List.rev reversed)

let expected_edits edits =
  let changed letters messages =
    (letters, Edited (render_characters letters) :: messages)
  in
  let step (letters, messages) = function
    | Insert inserted -> changed (List.rev_append inserted letters) messages
    | Break_line -> changed ("\n" :: letters) messages
    | Indent -> changed (" " :: " " :: " " :: " " :: letters) messages
    | Erase_last -> (
        match letters with
        | [] -> ([], messages)
        | _ :: remaining -> changed remaining messages)
  in
  let letters, messages = List.fold_left step ([], []) edits in
  (render_characters letters, List.rev messages)

let show_edit = function
  | Insert characters ->
      Printf.sprintf "Insert %S" (String.concat "" characters)
  | Erase_last -> "Backspace"
  | Break_line -> "Enter"
  | Indent -> "Tab"

let key_of_edit = function
  | Insert characters -> Offscreen.Text (String.concat "" characters)
  | Erase_last -> Offscreen.Backspace
  | Break_line -> Offscreen.Enter
  | Indent -> Offscreen.Tab

let text_message_trace view keys =
  let update messages message = App.Continue (message :: messages) in
  with_view [] update view (fun t ->
      click t;
      Offscreen.keys t keys;
      List.rev (Offscreen.model t))

let show_text_message = function
  | Edited text -> Printf.sprintf "Edited %S" text
  | Submitted text -> Printf.sprintf "Submitted %S" text

let text_events =
  let input = Gen.list_size (Gen.int_range 0 48) edit_gen in
  Test.make ~name:"Text and search events keep ordered snapshots of each edit"
    ~count:150 ~print:(Print.list show_edit) input (fun edits ->
      let value = Value.const "" in
      let on_change s = Edited s and on_submit s = Submitted s in
      let views =
        [
          ("Text", Widget.text_input ~value ~on_change ~on_submit ());
          ("Search", Widget.search_input ~value ~on_change ~on_submit ());
        ]
      in
      let final_text, edits_expected = expected_edits edits in
      let keys = List.map key_of_edit edits @ [ Enter ] in
      List.iter
        (fun (name, view) ->
          check_equal (name ^ " event trace")
            (Print.list show_text_message)
            (edits_expected @ [ Submitted final_text ])
            (text_message_trace view keys))
        views;
      true)

let text_area_events =
  let edit =
    Gen.oneof [ edit_gen; edit_gen; Gen.return Break_line; Gen.return Indent ]
  in
  let input = Gen.list_size (Gen.int_range 0 48) edit in
  Test.make ~name:"Text area edits preserve line breaks and indentation"
    ~count:120 ~print:(Print.list show_edit) input (fun edits ->
      let view =
        Widget.text_area ~rows:4 ~value:(Value.const "")
          ~on_change:(fun s -> Edited s)
          ()
      in
      let _, expected = expected_edits edits in
      let actual = text_message_trace view (List.map key_of_edit edits) in
      check_equal "Text area event trace"
        (Print.list show_text_message)
        expected actual;
      true)

type format = Png | Jpeg | Webp

type direction = Next | Previous

let show_format = function
  | Png -> "PNG"
  | Jpeg -> "JPEG"
  | Webp -> "WebP"

let formats = [ Png; Jpeg; Webp ]

let choices = List.map (fun value -> (value, show_format value)) formats

let move selection = function
  | Next -> (
      match selection with
      | Png -> Jpeg
      | Jpeg -> Webp
      | Webp -> Png)
  | Previous -> (
      match selection with
      | Png -> Webp
      | Webp -> Jpeg
      | Jpeg -> Png)

let dropdown_step ~accept ((selected, messages) as model) (moves, confirm) =
  let candidate = List.fold_left move selected moves in
  if (not confirm) || candidate = selected then model
  else ((if accept then candidate else selected), candidate :: messages)

let show_direction = function
  | Next -> "Down"
  | Previous -> "Up"

let show_attempt (moves, confirm) =
  let last = if confirm then "Enter" else "Escape" in
  String.concat " " (List.map show_direction moves @ [ last ])

let check_dropdown ~accept initial attempts =
  let view =
    Widget.dropdown ~label:"Format" ~equal:( = ) ~choices
      ~value:(Value.from_model fst) ~on_change:Fun.id ()
  in
  let update (current, messages) selection =
    App.Continue ((if accept then selection else current), selection :: messages)
  in
  let key = function
    | Next -> Offscreen.Down
    | Previous -> Offscreen.Up
  in
  let show_model (selected, messages) =
    Printf.sprintf "selected=%s, events=%s" (show_format selected)
      (Print.list show_format (List.rev messages))
  in
  let initial = (initial, []) in
  with_view initial update view (fun t ->
      ignore
        (List.fold_left
           (fun model ((moves, confirm) as attempt) ->
             click t;
             Offscreen.keys t
               (List.map key moves @ [ (if confirm then Enter else Escape) ]);
             let expected = dropdown_step ~accept model attempt in
             let context =
               Printf.sprintf "Accept=%b, from %s, keys: %s" accept
                 (show_format (fst model))
                 (show_attempt attempt)
             in
             check_equal context show_model expected (Offscreen.model t);
             expected)
           initial attempts))

let dropdown_events =
  let moves = Gen.list_size (Gen.int_range 0 7) (choose [ Next; Previous ]) in
  let attempts = Gen.list_size (Gen.int_range 1 8) (Gen.pair moves Gen.bool) in
  let input = Gen.pair (choose formats) attempts in
  Test.make
    ~name:"Dropdown navigation agrees with accepting and rejecting models"
    ~count:100
    ~print:(Print.pair show_format (Print.list show_attempt))
    input
    (fun (initial, attempts) ->
      check_dropdown ~accept:true initial attempts;
      (* A repeat starts from the old choice if the binding restored it. *)
      check_dropdown ~accept:false initial
        (List.concat_map (fun x -> [ x; x ]) attempts);
      true)

let segmented_events =
  let choice = choose formats in
  let input = Gen.pair choice (Gen.list_size (Gen.int_range 1 20) choice) in
  let show_model = Print.pair show_format (Print.list show_format) in
  let select current candidate =
    if candidate = Webp then current else candidate
  in
  let update (current, events) candidate =
    App.Continue (select current candidate, candidate :: events)
  in
  let check orientation initial attempts =
    let view =
      Widget.column ~padding:0 ~spacing:0
        [
          Widget.segmented ~orientation ~label:"" ~equal:( = ) ~choices
            ~value:(Value.from_model fst) ~on_change:Fun.id ();
        ]
    in
    let initial = (initial, []) in
    with_view initial update view (fun t ->
        let step ((current, events) as model) candidate =
          let index =
            match candidate with
            | Png -> 0
            | Jpeg -> 1
            | Webp -> 2
          in
          let x, y =
            match orientation with
            | Widget.Horizontal -> (((index * 160) + 80) / 3, 10)
            | Widget.Vertical -> (10, (index * 20) + 10)
          in
          Offscreen.click t ~x ~y;
          let expected =
            if current = candidate then model
            else (select current candidate, candidate :: events)
          in
          check_equal
            ("Select " ^ show_format candidate)
            show_model expected (Offscreen.model t);
          expected
        in
        ignore (List.fold_left step initial attempts))
  in
  Test.make ~name:"Segmented choices follow clicks and restore rejected values"
    ~count:100
    ~print:(Print.pair show_format (Print.list show_format))
    input
    (fun (initial, attempts) ->
      (* A repeated click is silent after acceptance and retries a rejection. *)
      let attempts = List.concat_map (fun x -> [ x; x ]) attempts in
      check Widget.Horizontal initial attempts;
      check Widget.Vertical initial attempts;
      true)

let scroll_events =
  (* At scale 1 these unpadded buttons are 20 px high, and the viewport is 60 px. *)
  let row_height, viewport = (20, 60) in
  let probes =
    Gen.pair (Gen.int_range (-159) 159) (Gen.int_range 0 (viewport - 1))
  in
  let input =
    Gen.pair (Gen.int_range 1 12) (Gen.list_size (Gen.int_range 1 24) probes)
  in
  let show_probe (half_pixels, y) =
    Printf.sprintf "%g px at y=%d" (float_of_int half_pixels /. 2.) y
  in
  Test.make ~name:"Scrolling reveals the expected rows and stops at the bounds"
    ~count:100
    ~print:(Print.pair Print.int (Print.list show_probe))
    input
    (fun (count, probes) ->
      let rows =
        List.init count (fun i ->
            Widget.button ~text:(string_of_int i) ~on_click:i ())
      in
      let scroll =
        Widget.scroll ~height_units:3 (Widget.column ~spacing:0 rows)
      in
      (* A parent column assigns the requested height instead of filling the raster. *)
      let view = Widget.column [ scroll ] in
      let max_offset = max 0 ((count * row_height) - viewport) in
      with_view []
        (fun messages row -> App.Continue (row :: messages))
        view
        (fun t ->
          let step (offset, remainder, expected) ((delta, y) as probe) =
            (* Use integer half-pixels in the model. BUI does not carry a
             remainder past the end it is moving toward. *)
            let total = remainder + delta in
            let whole = total / 2 in
            let next = min max_offset (max 0 (offset + whole)) in
            let at_end =
              (delta < 0 && next = 0) || (delta > 0 && next = max_offset)
            in
            let remainder = if at_end then 0 else total - (2 * whole) in
            Offscreen.scroll t ~x:12 ~y (Pixels (float_of_int delta /. 2.));
            Offscreen.click t ~x:12 ~y;
            let hit = (next + y) / row_height in
            let expected = if hit < count then hit :: expected else expected in
            check_equal
              (Printf.sprintf "%s, expected offset %d" (show_probe probe) next)
              (fun rows -> Print.list Print.int (List.rev rows))
              expected (Offscreen.model t);
            (next, remainder, expected)
          in
          ignore (List.fold_left step (0, 0, []) probes));
      true)

type list_message = Advance | Pick of string

type list_model = {
  order : string list;
  pending : string list list;
  picks : string list;
}

let keyed_order =
  let distinct keys =
    List.fold_left
      (fun seen key -> if List.mem key seen then seen else key :: seen)
      [] keys
    |> List.rev
  in
  let order =
    Gen.map distinct
      (Gen.list_size (Gen.int_range 0 7) (choose [ "a"; "b"; "c"; "d"; "e" ]))
  in
  let input = Gen.list_size (Gen.int_range 1 15) order in
  let show = Print.list Print.string in
  let grid_columns count = if count >= 3 then 3 else 2 in
  let check layout orders =
    let name =
      match layout with
      | `Row -> "Row"
      | `Column -> "Column"
      | `Grid -> "Grid"
    in
    let created = ref [] in
    let item key =
      created := key :: !created;
      Widget.button ~text:key ~on_click:(Pick key) ()
    in
    let keys m = m.order in
    let children =
      match layout with
      | `Row -> Widget.keyed_row ~spacing:0 ~keys ~item ()
      | `Column -> Widget.keyed_column ~spacing:0 ~keys ~item ()
      | `Grid ->
          Widget.keyed_grid
            ~columns:
              (Value.from_model (fun m -> grid_columns (List.length m.order)))
            ~keys ~item ()
    in
    let view =
      Widget.column ~spacing:0
        [ Widget.button ~text:"Advance" ~on_click:Advance (); children ]
    in
    let update model = function
      | Advance -> (
          match model.pending with
          | order :: pending -> App.Continue { order; pending; picks = [] }
          | [] -> assert false)
      | Pick key -> App.Continue { model with picks = key :: model.picks }
    in
    let init = { order = []; pending = orders; picks = [] } in
    Offscreen.with_view ~width:160 ~height:150 ~init ~update view (fun t ->
        let step old next =
          created := [];
          click t;
          check_equal
            (name ^ " child factories")
            show
            (List.filter (fun key -> not (List.mem key old)) next)
            (List.rev !created);
          (match layout with
          | `Column ->
              for i = 0 to 5 do
                Offscreen.click t ~x:12 ~y:(30 + (i * 20))
              done
          | `Row | `Grid ->
              let count = List.length next in
              let columns =
                if layout = `Grid then grid_columns count else count
              in
              if count = 0 then Offscreen.click t ~x:12 ~y:30
              else
                for i = 0 to count - 1 do
                  let col = i mod columns and row = i / columns in
                  let x = ((col * 160) + 80) / columns in
                  (* At scale 1, a 20-pixel grid row leaves a 2-pixel gap. *)
                  let y = 30 + (row * 22) in
                  Offscreen.click t ~x ~y
                done);
          check_equal
            (name ^ " visible child order")
            show next
            (List.rev (Offscreen.model t).picks);
          next
        in
        ignore (List.fold_left step [] orders))
  in
  Test.make ~name:"Keyed layouts keep order and reuse surviving children"
    ~count:100 ~print:(Print.list show) input (fun orders ->
      check `Column orders;
      check `Row orders;
      check `Grid orders;
      true)

type tab_message = Select_tab of bool | Visit_page of bool

let tab_selection =
  let attempts = Gen.list_size (Gen.int_range 1 20) Gen.bool in
  let input = Gen.pair Gen.bool (Gen.pair Gen.bool attempts) in
  let show message =
    match message with
    | Select_tab b -> Printf.sprintf "Select %b" b
    | Visit_page b -> Printf.sprintf "Visit %b" b
  in
  Test.make ~name:"Tabs route clicks to the model's selected page" ~count:100
    ~print:
      (Print.pair Print.bool (Print.pair Print.bool (Print.list Print.bool)))
    input
    (fun (accept, (initial, attempts)) ->
      let page b label =
        (b, label, Widget.button ~text:label ~on_click:(Visit_page b) ())
      in
      let view =
        Widget.tabs ~equal:Bool.equal
          ~pages:[ page false "A"; page true "B" ]
          ~selected:(Value.from_model fst)
          ~on_change:(fun b -> Select_tab b)
          ()
      in
      let update (selected, events) msg =
        let selected =
          match msg with
          | Select_tab b when accept -> b
          | _ -> selected
        in
        App.Continue (selected, msg :: events)
      in
      with_view (initial, []) update view (fun t ->
          let step (current, events) requested =
            Offscreen.click t ~x:(if requested then 65 else 10) ~y:10;
            Offscreen.click t ~x:12 ~y:35;
            let events =
              if current = requested then events
              else Select_tab requested :: events
            in
            let selected = if accept then requested else current in
            let expected = (selected, Visit_page selected :: events) in
            check_equal "Tab selection and routing"
              (Print.pair Print.bool (Print.list show))
              expected (Offscreen.model t);
            expected
          in
          ignore (List.fold_left step (initial, []) attempts));
      true)

type panel_message = Toggle_panel | Visit_body | Visit_footer

let panel_visibility =
  let clicks = Gen.list_size (Gen.int_range 1 25) Gen.bool in
  let input = Gen.pair Gen.bool (Gen.pair Gen.bool clicks) in
  let show_action header = if header then "header" else "below header" in
  let show_message = function
    | Toggle_panel -> "Toggle"
    | Visit_body -> "Body"
    | Visit_footer -> "Footer"
  in
  Test.make ~name:"Panels hide their body when the model is collapsed"
    ~count:100
    ~print:
      (Print.pair Print.bool (Print.pair Print.bool (Print.list show_action)))
    input
    (fun (accept, (initial, clicks)) ->
      let panel =
        Widget.panel ~title:"Panel" ~expanded:fst ~on_toggle:Toggle_panel
          (Widget.button ~text:"Body" ~on_click:Visit_body ())
      in
      let view =
        Widget.column ~spacing:0
          [ panel; Widget.button ~text:"Footer" ~on_click:Visit_footer () ]
      in
      let update (expanded, events) event =
        let expanded =
          if accept && event = Toggle_panel then not expanded else expanded
        in
        App.Continue (expanded, event :: events)
      in
      with_view (initial, []) update view (fun t ->
          let step (expanded, events) header =
            Offscreen.click t ~x:12 ~y:(if header then 10 else 35);
            let event =
              if header then Toggle_panel
              else if expanded then Visit_body
              else Visit_footer
            in
            let next = if accept && header then not expanded else expanded in
            let expected = (next, event :: events) in
            check_equal "Panel layout and input routing"
              (Print.pair Print.bool (Print.list show_message))
              expected (Offscreen.model t);
            expected
          in
          ignore (List.fold_left step (initial, []) clicks));
      true)

let theme_selection =
  let width, height = (160, 60) in
  let background t =
    Bytes.sub_string (Offscreen.rgb t) (((width * height) - 1) * 3) 3
  in
  let snapshot ?theme () =
    Offscreen.with_view ?theme ~width ~height ~init:()
      ~update:(fun () _ -> App.Continue ())
      (Widget.column []) background
  in
  let reference =
    lazy
      (let baseline = snapshot () in
       let dark = snapshot ~theme:(Value.const Theme.Dark) () in
       let light = snapshot ~theme:(Value.const Theme.Light) () in
       assert (dark <> light);
       (baseline, dark, light))
  in
  let input = Gen.pair Gen.bool (Gen.list_size (Gen.int_range 1 20) Gen.bool) in
  Test.make ~name:"Theme changes follow the model and stay within the session"
    ~count:100
    ~print:(Print.pair Print.bool (Print.list Print.bool))
    input
    (fun (initial, choices) ->
      let baseline, dark, light = Lazy.force reference in
      let theme is_light = if is_light then Theme.Light else Theme.Dark in
      let expected light_theme = if light_theme then light else dark in
      let view =
        Widget.column
          [
            Widget.row ~spacing:0
              [
                Widget.button ~text:"Dark" ~on_click:false ();
                Widget.button ~text:"Light" ~on_click:true ();
              ];
          ]
      in
      let update _ selected = App.Continue selected in
      Offscreen.with_view ~width ~height ~init:initial ~update
        ~theme:(Value.from_model theme) view (fun t ->
          check_equal "Initial background" Print.string (expected initial)
            (background t);
          List.iter
            (fun light_theme ->
              Offscreen.click t ~x:(if light_theme then 115 else 12) ~y:10;
              check_equal "Background after a theme message" Print.string
                (expected light_theme) (background t))
            choices);
      check_equal "Default background after closing" Print.string baseline
        (snapshot ());
      true)

let swatch_events =
  let input = Gen.pair (Gen.int_range 0 255) (Gen.int_range 10 60) in
  let show color =
    let r, g, b, a = Color.channels color in
    Printf.sprintf "(%g, %g, %g, %g)" r g b a
  in
  Test.make ~name:"Swatches report both drag colors and preserve alpha"
    ~count:100 ~print:(Print.pair Print.int Print.int) input
    (fun (alpha, distance) ->
      let a = float_of_int alpha /. 255. in
      let initial = Color.rgba ~r:1. ~g:0. ~b:0. ~a in
      let view =
        Widget.column
          [
            Widget.swatch ~label:"Accent" ~value:(Value.from_model fst)
              ~on_change:Fun.id ();
          ]
      in
      let update (_, events) color = App.Continue (color, color :: events) in
      Offscreen.with_view ~width:320 ~height:420 ~init:(initial, []) ~update
        view (fun t ->
          Offscreen.click t ~x:12 ~y:10;
          (* The picker starts at y=20. The HSV wheel center is (146,103)
           in this layout at scale 1. Zero saturation at value 1 is white. *)
          Offscreen.drag t ~from:(146, 103) ~to_:(146 + distance, 103);
          match List.rev (snd (Offscreen.model t)) with
          | [ first; last ] ->
              let white = Color.rgba ~r:1. ~g:1. ~b:1. ~a in
              check_equal "Wheel center" show white first;
              if Color.equal first last then
                Test.fail_report "The drag did not change the color.";
              let alpha_of color =
                let _, _, _, a = Color.channels color in
                a
              in
              check_equal "Alpha after a wheel drag" Print.float
                (alpha_of initial) (alpha_of last)
          | got ->
              Test.fail_reportf "Expected two color events, got %s"
                (Print.list show got));
      true)

let list_navigation =
  let count = 8 in
  let keys =
    Gen.list_size (Gen.int_range 1 20)
      (choose [ Offscreen.Up; Offscreen.Down; Offscreen.Home; Offscreen.End ])
  in
  let input = Gen.pair Gen.bool (Gen.pair (Gen.int_range 0 (count - 1)) keys) in
  let show = function
    | Offscreen.Up -> "Up"
    | Down -> "Down"
    | Home -> "Home"
    | End -> "End"
    | _ -> assert false
  in
  Test.make
    ~name:"List navigation reports only changes and handles rejected selections"
    ~count:100
    ~print:(Print.pair Print.bool (Print.pair Print.int (Print.list show)))
    input
    (fun (accept, (initial, keys)) ->
      let items = List.init count (fun i -> (i, Printf.sprintf "Item %d" i)) in
      let view =
        Widget.column
          [
            Widget.list_view ~equal:Int.equal ~rows:3 ~items
              ~value:(Value.from_model fst) ~on_change:Fun.id ();
          ]
      in
      let update (current, events) item =
        App.Continue ((if accept then item else current), item :: events)
      in
      with_view (initial, []) update view (fun t ->
          (* The top padding puts the pointer over the list without selecting a row. *)
          Offscreen.click t ~x:12 ~y:1;
          let step (current, events) key =
            Offscreen.keys t [ key ];
            let requested =
              match key with
              | Offscreen.Up -> max 0 (current - 1)
              | Down -> min (count - 1) (current + 1)
              | Home -> 0
              | End -> count - 1
              | _ -> assert false
            in
            let events =
              if requested = current then events else requested :: events
            in
            let expected = ((if accept then requested else current), events) in
            check_equal
              ("After " ^ show key)
              (Print.pair Print.int (Print.list Print.int))
              expected (Offscreen.model t);
            expected
          in
          ignore (List.fold_left step (initial, []) keys));
      true)

let grid_navigation =
  let count = 8 in
  let keys =
    Gen.list_size (Gen.int_range 1 32)
      (choose
         [
           Offscreen.Left;
           Offscreen.Right;
           Offscreen.Up;
           Offscreen.Down;
           Offscreen.Enter;
         ])
  in
  let show = function
    | Offscreen.Left -> "Left"
    | Right -> "Right"
    | Up -> "Up"
    | Down -> "Down"
    | Enter -> "Enter"
    | _ -> assert false
  in
  let show_event = function
    | `Choose n -> Printf.sprintf "Choose %d" n
    | `Activate n -> Printf.sprintf "Activate %d" n
  in
  Test.make ~name:"Grid navigation records activation at each key press"
    ~count:100 ~print:(Print.list show) keys (fun keys ->
      let items = List.init count (fun i -> (i, string_of_int i, None)) in
      let view =
        Widget.grid_view ~rows:2 ~equal:Int.equal ~items
          ~value:(Value.from_model fst)
          ~on_change:(fun i -> `Choose i)
          ~on_activate:(fun i -> `Activate i)
          ()
      in
      let update (selected, events) event =
        let selected =
          match event with
          | `Choose i -> i
          | `Activate _ -> selected
        in
        App.Continue (selected, event :: events)
      in
      let move ((selected, events) as model) key =
        if key = Offscreen.Enter then (selected, `Activate selected :: events)
        else
          let delta =
            match key with
            | Offscreen.Left -> -1
            | Right -> 1
            | Up -> -2
            | Down -> 2
            | _ -> assert false
          in
          let next = min (count - 1) (max 0 (selected + delta)) in
          if next = selected then model else (next, `Choose next :: events)
      in
      let init = (0, []) in
      (* At scale 1 the grid has two columns in 200 pixels. *)
      Offscreen.with_view ~width:200 ~height:180 ~init ~update view (fun t ->
          Offscreen.click t ~x:55 ~y:30;
          Offscreen.keys t keys;
          check_equal "Grid event trace"
            (Print.pair Print.int (Print.list show_event))
            (List.fold_left move init keys)
            (Offscreen.model t));
      true)

let tree_navigation =
  let keys =
    Gen.list_size (Gen.int_range 1 28)
      (choose
         [
           Offscreen.Left;
           Offscreen.Right;
           Offscreen.Up;
           Offscreen.Down;
           Offscreen.Home;
           Offscreen.End;
         ])
  in
  let input = Gen.pair (Gen.int_range 1 7) (Gen.pair Gen.bool keys) in
  let show = function
    | Offscreen.Left -> "Left"
    | Right -> "Right"
    | Up -> "Up"
    | Down -> "Down"
    | Home -> "Home"
    | End -> "End"
    | _ -> assert false
  in
  let show_event = function
    | `Select item -> Printf.sprintf "Select %d" item
    | `Expansion (item, open_) -> Printf.sprintf "Expansion %d %b" item open_
  in
  Test.make ~name:"Tree updates keep stable item keys and expansion snapshots"
    ~count:100
    ~print:(Print.pair Print.int (Print.pair Print.bool (Print.list show)))
    input
    (fun (children, (expanded, keys)) ->
      let outside = children + 1 in
      let leaves =
        List.init children (fun i -> Tree.item ~label:"Child" (i + 1) [])
      in
      let roots =
        [
          Tree.item ~expanded ~label:"Root" 0 leaves;
          Tree.item ~label:"Outside" outside [];
        ]
      in
      let view =
        Widget.column
          [
            Widget.tree_view ~rows:4 ~roots ~key:string_of_int
              ~selected:(Value.const (Some 0))
              ~on_change:(fun item -> `Select item)
              ~on_expansion_change:(fun item open_ -> `Expansion (item, open_))
              ();
          ]
      in
      let step (open_branch, item, events) key =
        let open_branch', next =
          match key with
          | Offscreen.Left when item = 0 -> (false, item)
          | Left when item <> outside -> (open_branch, 0)
          | Right when item = 0 -> (true, item)
          | Left | Right -> (open_branch, item)
          | Up -> (open_branch, if open_branch then max 0 (item - 1) else 0)
          | Down ->
              ( open_branch,
                if open_branch then min outside (item + 1) else outside )
          | Home -> (open_branch, 0)
          | End -> (open_branch, outside)
          | _ -> assert false
        in
        let events =
          if open_branch = open_branch' then events
          else `Expansion (0, open_branch') :: events
        in
        let events = if item = next then events else `Select next :: events in
        (open_branch', next, events)
      in
      let _, _, expected = List.fold_left step (expanded, 0, []) keys in
      let actual =
        with_view []
          (fun events item -> App.Continue (item :: events))
          view
          (fun t ->
            Offscreen.click t ~x:12 ~y:1;
            Offscreen.keys t keys;
            Offscreen.model t)
      in
      check_equal "Tree event trace"
        (fun events -> Print.list show_event (List.rev events))
        expected actual;
      true)

let image_pixels =
  let side = Gen.int_range 1 8 and channel = Gen.int_range 0 255 in
  let pixel = Gen.pair (Gen.pair channel channel) (Gen.pair channel Gen.bool) in
  let input =
    Gen.bind (Gen.pair side side) (fun (width, height) ->
        Gen.map
          (fun pixels -> ((width, height), pixels))
          (Gen.list_size (Gen.return (width * height)) pixel))
  in
  let show ((r, g), (b, opaque)) =
    Printf.sprintf "(%d,%d,%d,%b)" r g b opaque
  in
  Test.make ~name:"RGBA images preserve row order and fully transparent pixels"
    ~count:100
    ~print:(Print.pair (Print.pair Print.int Print.int) (Print.list show))
    input
    (fun ((width, height), pixels) ->
      let snapshot view =
        Offscreen.with_view ~width ~height ~init:()
          ~update:(fun () _ -> App.Continue ())
          view Offscreen.rgb
      in
      let source = Bytes.create (width * height * 4) in
      let expected = snapshot (Widget.column []) in
      let put buffer offset r g b =
        Bytes.set buffer offset (Char.chr r);
        Bytes.set buffer (offset + 1) (Char.chr g);
        Bytes.set buffer (offset + 2) (Char.chr b)
      in
      List.iteri
        (fun i ((r, g), (b, opaque)) ->
          put source (4 * i) r g b;
          Bytes.set source ((4 * i) + 3) (if opaque then '\255' else '\000');
          if opaque then put expected (3 * i) r g b)
        pixels;
      let image = Image.rgba8_of_bytes ~width ~height source in
      let actual =
        snapshot (Widget.image ~fit:Image.Fill (Value.const image))
      in
      check_equal "Rendered pixels"
        (fun bytes -> Print.string (Bytes.to_string bytes))
        expected actual;
      true)

let decoded_pixels =
  let side = Gen.int_range 1 8 in
  let input =
    Gen.bind (Gen.pair side side) (fun (width, height) ->
        Gen.map
          (fun rgb -> ((width, height), rgb))
          (Gen.list_size
             (Gen.return (3 * width * height))
             (Gen.int_range 0 255)))
  in
  Test.make ~name:"Decoding PPM data preserves all RGB pixels" ~count:100
    ~print:(Print.pair (Print.pair Print.int Print.int) (Print.list Print.int))
    input
    (fun ((width, height), pixels) ->
      let rgb = String.of_seq (List.to_seq (List.map Char.chr pixels)) in
      let encoded = Printf.sprintf "P6\n%d %d\n255\n%s" width height rgb in
      let image =
        match Image.decode encoded with
        | Ok image -> image
        | Error error -> Test.fail_report (Image.error_message error)
      in
      check_equal "Decoded size"
        (Print.pair Print.int Print.int)
        (width, height) (Image.size image);
      let actual =
        Offscreen.with_view ~width ~height ~init:()
          ~update:(fun () _ -> App.Continue ())
          (Widget.image ~fit:Image.Fill (Value.const image))
          Offscreen.rgb
      in
      check_equal "Decoded pixels" Print.string rgb (Bytes.to_string actual);
      true)

let shortcut_dispatch =
  let mods = Gen.pair Gen.bool (Gen.pair Gen.bool Gen.bool) in
  let stroke = Gen.pair (choose [ 'r'; 'R'; 's'; 'S' ]) mods in
  let input = Gen.list_size (Gen.int_range 0 32) stroke in
  let show (letter, (ctrl, (shift, alt))) =
    Printf.sprintf "%c (ctrl=%b, shift=%b, alt=%b)" letter ctrl shift alt
  in
  let key (letter, (ctrl, (shift, alt))) =
    Shortcut.make ~ctrl ~shift ~alt (Shortcut.Letter letter)
  in
  let shortcuts =
    [
      (key ('r', (true, (false, false))), 1);
      (key ('r', (true, (true, false))), 2);
      (key ('s', (false, (false, true))), 3);
      (key ('s', (true, (true, true))), 4);
    ]
  in
  Test.make ~name:"Shortcuts match exact modifiers and queue messages in order"
    ~count:100 ~print:(Print.list show) input (fun strokes ->
      let expected =
        List.filter_map
          (fun (letter, mods) ->
            match (Char.lowercase_ascii letter, mods) with
            | 'r', (true, (false, false)) -> Some 1
            | 'r', (true, (true, false)) -> Some 2
            | 's', (false, (false, true)) -> Some 3
            | 's', (true, (true, true)) -> Some 4
            | _ -> None)
          strokes
      in
      let actual =
        Offscreen.with_view ~shortcuts ~width:80 ~height:60 ~init:[]
          ~update:(fun events msg -> App.Continue (msg :: events))
          (Widget.column [])
          (fun t ->
            Offscreen.keys t
              (List.map (fun stroke -> Offscreen.Chord (key stroke)) strokes);
            List.rev (Offscreen.model t))
      in
      check_equal "Shortcut messages" (Print.list Print.int) expected actual;
      true)

let menu_navigation =
  let enabled = Gen.list_size (Gen.int_range 1 5) Gen.bool in
  let input = Gen.pair enabled (Gen.int_range 1 16) in
  Test.make ~name:"Menu navigation skips disabled actions and separators"
    ~count:100
    ~print:(Print.pair (Print.list Print.bool) Print.int)
    input
    (fun (enabled, steps) ->
      let items =
        List.mapi
          (fun id enabled ->
            Menu.action ~enabled ~label:(Printf.sprintf "Action %d" id) id)
          enabled
        |> List.concat_map (fun item -> [ item; Menu.separator ])
      in
      let ids =
        List.init (List.length enabled) Fun.id |> List.filter (List.nth enabled)
      in
      let expected =
        match ids with
        | [] -> []
        | _ -> [ List.nth ids ((steps - 1) mod List.length ids) ]
      in
      let view =
        Widget.column [ Widget.menu_button ~text:"Actions" ~items () ]
      in
      let actual =
        Offscreen.with_view ~width:240 ~height:220 ~init:[]
          ~update:(fun events msg -> App.Continue (msg :: events))
          view
          (fun t ->
            Offscreen.click t ~x:12 ~y:10;
            Offscreen.keys t
              (List.init steps (fun _ -> Offscreen.Down) @ [ Enter ]);
            Offscreen.model t)
      in
      check_equal "Menu action messages" (Print.list Print.int) expected actual;
      true)

let number_commits =
  let input = Gen.pair (Gen.int_range (-120) 120) (Gen.int_range 1 12) in
  let edit text field =
    with_view []
      (fun changes value -> App.Continue (value :: changes))
      (Widget.column [ field ])
      (fun t ->
        Offscreen.click t ~x:80 ~y:10;
        Offscreen.keys t [ Text text; Enter ];
        Offscreen.model t)
  in
  let floor_div numerator denominator =
    let quotient = numerator / denominator in
    if numerator mod denominator < 0 then quotient - 1 else quotient
  in
  Test.make ~name:"Numeric editors commit bounded floats and integers"
    ~count:100 ~print:(Print.pair Print.int Print.int) input
    (fun (numerator, denominator) ->
      let text = Printf.sprintf "%d / %d" numerator denominator in
      let floats =
        edit text
          (Widget.float_input ~label:"Value" ~min:(-10.) ~max:10.
             ~value:(Value.const 0.) ~on_change:Fun.id ())
      in
      let expected =
        min 10.
          (max (-10.) (float_of_int numerator /. float_of_int denominator))
      in
      (match floats with
      | [] when expected = 0. -> ()
      | [ value ] when expected <> 0. && Float.abs (value -. expected) < 1e-12
        ->
          ()
      | _ ->
          Test.fail_reportf "Expected float %g, got %s" expected
            (Print.list Print.float floats));
      let integers =
        edit text
          (Widget.int_input ~label:"Count" ~min:(-10) ~max:10
             ~value:(Value.const 0) ~on_change:Fun.id ())
      in
      let rounded =
        floor_div ((2 * numerator) + denominator) (2 * denominator)
      in
      let expected = min 10 (max (-10) rounded) in
      check_equal "Integer changes" (Print.list Print.int)
        (if expected = 0 then [] else [ expected ])
        integers;
      true)

type inbox_action = Post of int | Click | Flush

let inbox_batches =
  let actions =
    Gen.oneof
      [
        Gen.map (fun n -> Post n) (Gen.int_range 1 20);
        Gen.return Click;
        Gen.return Flush;
      ]
  in
  let input = Gen.list_size (Gen.int_range 1 30) actions in
  let show = function
    | Post n -> Printf.sprintf "Post %d" n
    | Click -> "Click"
    | Flush -> "Flush"
  in
  Test.make
    ~name:
      "Inbox batches deliver native input first, then posted messages in order"
    ~count:100 ~print:(Print.list show) input (fun actions ->
      let view = Widget.button ~text:"Click" ~on_click:0 () in
      with_view []
        (fun messages message -> App.Continue (message :: messages))
        view
        (fun t ->
          let inbox = Offscreen.inbox t in
          let step (pending, seen) action =
            let expected =
              match action with
              | Post n ->
                  assert (App.Inbox.post inbox n);
                  (n :: pending, seen)
              | Click ->
                  click t;
                  ([], pending @ (0 :: seen))
              | Flush ->
                  Offscreen.flush t;
                  ([], pending @ seen)
            in
            check_equal (show action) (Print.list Print.int) (snd expected)
              (Offscreen.model t);
            expected
          in
          ignore (List.fold_left step ([], []) actions));
      true)

type boolean_action =
  | Boolean_click
  | Boolean_enable of bool
  | Boolean_accept of bool
  | Boolean_set of bool

let boolean_controls =
  let action =
    Gen.oneof
      [
        Gen.return Boolean_click;
        Gen.map (fun b -> Boolean_enable b) Gen.bool;
        Gen.map (fun b -> Boolean_accept b) Gen.bool;
        Gen.map (fun b -> Boolean_set b) Gen.bool;
      ]
  in
  let input =
    Gen.pair (Gen.int_range 0 2) (Gen.list_size (Gen.int_range 1 30) action)
  in
  let show = function
    | Boolean_click -> "Click"
    | Boolean_enable b -> Printf.sprintf "Enable %b" b
    | Boolean_accept b -> Printf.sprintf "Accept %b" b
    | Boolean_set b -> Printf.sprintf "Set %b" b
  in
  Test.make ~name:"Boolean controls respect enabled, accepted, and model values"
    ~count:150
    ~print:(Print.pair Print.int (Print.list show))
    input
    (fun (kind, actions) ->
      let value = Value.from_model (fun (v, _, _, _) -> v) in
      let enabled = Value.from_model (fun (_, e, _, _) -> e) in
      let on_change b = `Change b in
      let view =
        match kind with
        | 0 -> Widget.checkbox ~label:"Value" ~enabled ~value ~on_change ()
        | 1 -> Widget.toggle ~label:"Value" ~enabled ~value ~on_change ()
        | _ -> Widget.decorator ~enabled ~value ~on_change ()
      in
      let update (value, enabled, accept, seen) = function
        | `Change b ->
            App.Continue
              ((if accept then b else value), enabled, accept, b :: seen)
        | `Action (Boolean_enable b) -> App.Continue (value, b, accept, seen)
        | `Action (Boolean_accept b) -> App.Continue (value, enabled, b, seen)
        | `Action (Boolean_set b) -> App.Continue (b, enabled, accept, seen)
        | `Action Boolean_click -> assert false
      in
      let initial = (false, true, true, []) in
      with_view initial update view (fun t ->
          let step (value, enabled, accept, seen) action =
            let expected =
              match action with
              | Boolean_click ->
                  click t;
                  if enabled then
                    ( (if accept then not value else value),
                      enabled,
                      accept,
                      not value :: seen )
                  else (value, enabled, accept, seen)
              | _ -> (
                  assert (App.Inbox.post (Offscreen.inbox t) (`Action action));
                  Offscreen.flush t;
                  match action with
                  | Boolean_enable b -> (value, b, accept, seen)
                  | Boolean_accept b -> (value, enabled, b, seen)
                  | Boolean_set b -> (b, enabled, accept, seen)
                  | Boolean_click -> assert false)
            in
            let print (v, e, a, seen) =
              Printf.sprintf "value=%b enabled=%b accept=%b seen=%s" v e a
                (Print.list Print.bool seen)
            in
            check_equal (show action) print expected (Offscreen.model t);
            expected
          in
          ignore (List.fold_left step initial actions));
      true)

let direction_drags =
  let point = Gen.pair (Gen.int_range 0 99) (Gen.int_range 0 99) in
  let input = Gen.list_size (Gen.int_range 1 16) (Gen.pair point point) in
  let show_point = Print.pair Print.int Print.int in
  let expected (x, y) =
    let x = float (x - 50) /. 48. and y = float (50 - y) /. 48. in
    let length = sqrt ((x *. x) +. (y *. y)) in
    let x, y = if length > 1. then (x /. length, y /. length) else (x, y) in
    (x, y, sqrt (max 0. (1. -. (x *. x) -. (y *. y))))
  in
  let check context point direction =
    let ex, ey, ez = expected point in
    let x, y, z = Direction.coordinates direction in
    (* Rim projection can leave a small positive z after float rounding. *)
    if
      abs_float (x -. ex) > 2e-6
      || abs_float (y -. ey) > 2e-6
      || abs_float (z -. ez) > 0.001
      || z < 0.
      || abs_float ((x *. x) +. (y *. y) +. (z *. z) -. 1.) > 2e-6
    then
      Test.fail_reportf "%s at %s: expected (%g,%g,%g), got (%g,%g,%g)" context
        (show_point point) ex ey ez x y z
  in
  Test.make ~name:"Direction drags preserve unit vectors and ordered snapshots"
    ~count:100
    ~print:(Print.list (Print.pair show_point show_point))
    input
    (fun drags ->
      let initial = Direction.make ~x:0. ~y:0. ~z:1. in
      let view =
        Widget.direction ~value:(Value.from_model fst) ~on_change:Fun.id ()
      in
      Offscreen.with_view ~width:100 ~height:100 ~init:(initial, [])
        ~update:(fun (_, seen) d -> App.Continue (d, d :: seen))
        view
        (fun t ->
          let expected_points =
            List.fold_left
              (fun points (from, to_) ->
                Offscreen.drag t ~from ~to_;
                let current, _ = Offscreen.model t in
                let x0, y0 = from and x1, y1 = to_ in
                (* At scale 1, BUI starts a drag only beyond three pixels. *)
                let moved = abs (x1 - x0) > 3 || abs (y1 - y0) > 3 in
                check "Final direction" (if moved then to_ else from) current;
                if moved then to_ :: from :: points else from :: points)
              [] drags
          in
          let _, snapshots = Offscreen.model t in
          check_equal "Direction event count" Print.int
            (List.length expected_points)
            (List.length snapshots);
          List.iter2 (check "Saved snapshot") expected_points snapshots);
      true)

type histogram_bins =
  | Mono_bins of int list
  | Rgb_bins of (int * (int * int)) list

let histogram_refreshes =
  let height = Gen.int_range 0 8 in
  let count = Gen.int_range 2 12 in
  let data =
    Gen.oneof
      [
        Gen.map (fun bins -> Mono_bins bins) (Gen.list_size count height);
        Gen.map
          (fun bins -> Rgb_bins bins)
          (Gen.list_size count (Gen.pair height (Gen.pair height height)));
      ]
  in
  let input = Gen.list_size (Gen.int_range 1 10) data in
  let show = function
    | Mono_bins bins -> "Single " ^ Print.list Print.int bins
    | Rgb_bins bins ->
        "RGB "
        ^ Print.list
            (Print.pair Print.int (Print.pair Print.int Print.int))
            bins
  in
  let histogram = function
    | Mono_bins bins ->
        Histogram.single (List.map (fun h -> float h /. 8.) bins)
    | Rgb_bins bins ->
        Histogram.rgb
          (List.map
             (fun (r, (g, b)) -> (float r /. 8., float g /. 8., float b /. 8.))
             bins)
  in
  Test.make ~name:"Histogram model refreshes match fresh native widgets"
    ~count:70 ~print:(Print.list show) input (fun bins ->
      let values = List.map histogram bins in
      let frames =
        List.map
          (fun data ->
            with_view ()
              (fun () () -> App.Continue ())
              (Widget.histogram (Value.const data))
              Offscreen.rgb)
          values
      in
      let initial = Histogram.single [ 0.; 0. ] in
      with_view initial
        (fun _ data -> App.Continue data)
        (Widget.histogram (Value.from_model Fun.id))
        (fun t ->
          List.iter2
            (fun data expected ->
              assert (App.Inbox.post (Offscreen.inbox t) data);
              Offscreen.flush t;
              if not (Bytes.equal expected (Offscreen.rgb t)) then
                Test.fail_report "Updated histogram differs from a fresh widget")
            values frames);
      true)

module Popover_lifecycle = struct
  type model = {
    present : bool;
    visible : bool;
    enabled : bool;
    accept : bool;
    checked : bool;
    changes : bool list;
  }

  type action =
    | Toggle_popup
    | Toggle_child
    | Escape_popup
    | Outside
    | Set_present of bool
    | Set_visible of bool
    | Set_enabled of bool
    | Set_accept of bool
    | Set_checked of bool

  let show = function
    | Toggle_popup -> "Toggle popup"
    | Toggle_child -> "Toggle child"
    | Escape_popup -> "Escape"
    | Outside -> "Click outside"
    | Set_present b -> Printf.sprintf "Present %b" b
    | Set_visible b -> Printf.sprintf "Visible %b" b
    | Set_enabled b -> Printf.sprintf "Enabled %b" b
    | Set_accept b -> Printf.sprintf "Accept %b" b
    | Set_checked b -> Printf.sprintf "Checked %b" b

  let configure model = function
    | Set_present present -> { model with present }
    | Set_visible visible -> { model with visible }
    | Set_enabled enabled -> { model with enabled }
    | Set_accept accept -> { model with accept }
    | Set_checked checked -> { model with checked }
    | Toggle_popup | Toggle_child | Escape_popup | Outside -> assert false

  let ready model = model.present && model.visible && model.enabled

  let update model = function
    | `Configure action -> App.Continue (configure model action)
    | `Changed checked ->
        App.Continue
          {
            model with
            checked = (if model.accept then checked else model.checked);
            changes = checked :: model.changes;
          }

  let print model =
    Printf.sprintf
      "present=%b visible=%b enabled=%b accept=%b checked=%b changes=%s"
      model.present model.visible model.enabled model.accept model.checked
      (Print.list Print.bool model.changes)

  let property =
    let action =
      [
        (4, Gen.return Toggle_popup);
        (5, Gen.return Toggle_child);
        (2, Gen.return Escape_popup);
        (1, Gen.return Outside);
        (1, Gen.map (fun b -> Set_present b) Gen.bool);
        (1, Gen.map (fun b -> Set_visible b) Gen.bool);
        (1, Gen.map (fun b -> Set_enabled b) Gen.bool);
        (1, Gen.map (fun b -> Set_accept b) Gen.bool);
        (1, Gen.map (fun b -> Set_checked b) Gen.bool);
      ]
      |> List.concat_map (fun (weight, generator) ->
          List.init weight (fun _ -> generator))
      |> Gen.oneof
    in
    let input = Gen.list_size (Gen.int_range 0 48) action in
    Test.make
      ~name:"Popover lifecycle preserves model values and child event order"
      ~count:150 ~print:(Print.list show) input (fun actions ->
        let initial =
          {
            present = true;
            visible = true;
            enabled = true;
            accept = true;
            checked = false;
            changes = [];
          }
        in
        let state = Value.from_model Fun.id in
        let view =
          Widget.keyed_column ~padding:0 ~spacing:0
            ~keys:(fun m -> if m.present then [ "tools" ] else [])
            ~item:(fun _ ->
              Widget.popover ~text:"Tools"
                ~enabled:(Value.map (fun m -> m.enabled) state)
                (Widget.checkbox ~label:"Checked"
                   ~value:(Value.map (fun m -> m.checked) state)
                   ~on_change:(fun checked -> `Changed checked)
                   ())
              |> Widget.visible (Value.map (fun m -> m.visible) state))
            ()
        in
        Offscreen.with_view ~width:320 ~height:200 ~init:initial ~update view
          (fun t ->
            let step (model, opened) action =
              let expected, opened =
                match action with
                | Toggle_popup ->
                    Offscreen.click t ~x:12 ~y:10;
                    (model, (not opened) && ready model)
                | Toggle_child ->
                    Offscreen.click t ~x:20 ~y:38;
                    if opened then
                      let checked = not model.checked in
                      ( {
                          model with
                          checked =
                            (if model.accept then checked else model.checked);
                          changes = checked :: model.changes;
                        },
                        true )
                    else (model, false)
                | Escape_popup ->
                    Offscreen.keys t [ Escape ];
                    (model, false)
                | Outside ->
                    Offscreen.click t ~x:300 ~y:180;
                    (model, false)
                | Set_present _ | Set_visible _ | Set_enabled _ | Set_accept _
                | Set_checked _ ->
                    assert (
                      App.Inbox.post (Offscreen.inbox t) (`Configure action));
                    Offscreen.flush t;
                    let model = configure model action in
                    (model, opened && ready model)
              in
              check_equal (show action) print expected (Offscreen.model t);
              (expected, opened)
            in
            (* Fixed probes ensure every run covers mounted and remounted bodies.
             The generated middle can shrink independently. *)
            let prefix =
              [
                Toggle_popup;
                Toggle_child;
                Escape_popup;
                Set_checked true;
                Toggle_popup;
                Toggle_child;
                Set_present false;
                Set_present true;
              ]
            in
            let suffix =
              [
                Set_present true;
                Set_visible true;
                Set_enabled true;
                Set_accept true;
                Escape_popup;
                Toggle_popup;
                Toggle_child;
                Set_present false;
                Toggle_child;
              ]
            in
            ignore
              (List.fold_left step (initial, false) (prefix @ actions @ suffix)));
        true)
end

let () =
  QCheck_base_runner.run_tests_main
    [
      text_events;
      text_area_events;
      dropdown_events;
      segmented_events;
      scroll_events;
      keyed_order;
      tab_selection;
      panel_visibility;
      theme_selection;
      swatch_events;
      list_navigation;
      grid_navigation;
      tree_navigation;
      image_pixels;
      decoded_pixels;
      shortcut_dispatch;
      menu_navigation;
      number_commits;
      inbox_batches;
      boolean_controls;
      direction_drags;
      histogram_refreshes;
      Popover_lifecycle.property;
    ]
