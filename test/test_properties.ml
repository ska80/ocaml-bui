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

type edit = Insert of string list | Erase_last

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

let expected_text_messages edits =
  let step (letters, messages) = function
    | Insert inserted ->
        let letters = List.rev_append inserted letters in
        (letters, Edited (render_characters letters) :: messages)
    | Erase_last -> (
        match letters with
        | [] -> ([], messages)
        | _ :: remaining ->
            (remaining, Edited (render_characters remaining) :: messages))
  in
  let letters, messages = List.fold_left step ([], []) edits in
  List.rev (Submitted (render_characters letters) :: messages)

let show_edit = function
  | Insert characters ->
      Printf.sprintf "Insert %S" (String.concat "" characters)
  | Erase_last -> "Backspace"

let show_text_message = function
  | Edited text -> Printf.sprintf "Edited %S" text
  | Submitted text -> Printf.sprintf "Submitted %S" text

let text_events =
  let input = Gen.list_size (Gen.int_range 0 48) edit_gen in
  Test.make ~name:"Text events keep ordered snapshots of each edit" ~count:150
    ~print:(Print.list show_edit) input (fun edits ->
      let view =
        Widget.text_input ~value:(Value.const "")
          ~on_change:(fun s -> Edited s)
          ~on_submit:(fun s -> Submitted s)
          ()
      in
      let key = function
        | Insert characters -> Offscreen.Text (String.concat "" characters)
        | Erase_last -> Offscreen.Backspace
      in
      let update messages message = App.Continue (message :: messages) in
      let actual =
        with_view [] update view (fun t ->
            click t;
            Offscreen.keys t (List.map key edits @ [ Enter ]);
            List.rev (Offscreen.model t))
      in
      check_equal "Text event trace"
        (Print.list show_text_message)
        (expected_text_messages edits)
        actual;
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

let () = QCheck_base_runner.run_tests_main [ text_events; dropdown_events ]
