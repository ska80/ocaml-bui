open Bui
module W = Widget
module V = Value
module S = Text_selection
module R = Text_reveal

let document =
  String.concat "\n"
    ([ "é first line" ]
    @ List.init 16 (fun i -> Printf.sprintf "Line %d" (i + 1))
    @ [ "@ Last line 🙂" ])

let tail = R.at (String.length document)

let red = Color.rgb ~r:1. ~g:0. ~b:0.

type message =
  | Edit of string
  | Select of S.t
  | Reveal of R.t option
  | Set_document of string * S.t * R.t option
  | Noop

type model = {
  text : string;
  selection : S.t;
  reveal : R.t option;
  events : message list;
}

let initial =
  { text = document; selection = S.cursor 0; reveal = None; events = [] }

let update model = function
  | Edit text as message ->
      App.Continue { model with text; events = message :: model.events }
  | Select selection as message ->
      App.Continue { model with selection; events = message :: model.events }
  | Reveal reveal -> App.Continue { model with reveal }
  | Set_document (text, selection, reveal) ->
      App.Continue { model with text; selection; reveal }
  | Noop -> App.Continue model

let spans model =
  match String.index_opt model.text '@' with
  | None -> []
  | Some first ->
      [
        Text_span.make ~background:red ~first ~last:(String.length model.text)
          ();
      ]

let view ?(reveal = V.from_model (fun m -> m.reveal)) () =
  W.column
    [
      W.text_area ~rows:3 ~reveal ~spans:(V.from_model spans)
        ~value:(V.from_model (fun m -> m.text))
        ~selection:(V.from_model (fun m -> m.selection))
        ~on_change:(fun text -> Edit text)
        ~on_selection_change:(fun selection -> Select selection)
        ();
    ]

let with_view init view use =
  Offscreen.with_view ~theme:(V.const Theme.Dark) ~width:220 ~height:100 ~init
    ~update view use

let last_line_visible t =
  let rgb = Offscreen.rgb t in
  let rec find i =
    i + 2 < Bytes.length rgb
    && (Bytes.get_uint8 rgb i = 255
        && Bytes.get_uint8 rgb (i + 1) = 0
        && Bytes.get_uint8 rgb (i + 2) = 0
       || find (i + 3))
  in
  find 0

let post t message = assert (App.Inbox.post (Offscreen.inbox t) message)

let apply t message =
  post t message;
  Offscreen.flush t

let scroll_up t = Offscreen.scroll t ~x:12 ~y:10 (Notches (-16))

let test_initial_reveal () =
  with_view initial
    (view ~reveal:(V.const (Some tail)) ())
    (fun t ->
      assert (last_line_visible t);
      assert (Offscreen.model t = initial))

let test_repeat_and_resize () =
  with_view initial (view ()) (fun t ->
      assert (not (last_line_visible t));
      apply t (Reveal (Some tail));
      assert (last_line_visible t);
      scroll_up t;
      assert (not (last_line_visible t));
      apply t Noop;
      apply t (Reveal (Some (R.at (String.length document))));
      Offscreen.resize t ~width:260 ~height:120;
      assert (not (last_line_visible t));
      let again = Some (R.at ~revision:1 (String.length document)) in
      apply t (Reveal again);
      assert (last_line_visible t);
      scroll_up t;
      apply t (Reveal None);
      assert (not (last_line_visible t));
      apply t (Reveal again);
      assert (last_line_visible t);
      apply t (Reveal (Some (R.at 0)));
      assert (not (last_line_visible t));
      assert ((Offscreen.model t).events = []))

let test_preserve_edit () =
  with_view initial (view ()) (fun t ->
      Offscreen.click t ~x:3 ~y:10;
      Offscreen.keys t [ Chord (Shortcut.make ~shift:true Right) ];
      let selected = S.make ~anchor:0 ~caret:2 in
      let before = Offscreen.model t in
      assert (S.equal before.selection selected);
      apply t (Reveal (Some tail));
      assert (last_line_visible t);
      assert (Offscreen.model t = { before with reveal = Some tail });
      Offscreen.keys t [ Text "x" ];
      let after = Offscreen.model t in
      let expected = "x" ^ String.sub document 2 (String.length document - 2) in
      assert (after.text = expected && S.equal after.selection (S.cursor 1));
      assert (
        after.events = [ Select (S.cursor 1); Edit expected; Select selected ]))

let test_final_text_and_selection () =
  with_view { initial with text = "Short" } (view ()) (fun t ->
      (* The first posted request would be invalid in either document. Only the
         final model is read, after the longer text and the new caret are set. *)
      post t (Reveal (Some (R.at (String.length document + 1))));
      apply t (Set_document (document, S.cursor 2, Some tail));
      assert (last_line_visible t);
      assert (S.equal (Offscreen.model t).selection (S.cursor 2));
      assert ((Offscreen.model t).events = []);
      (* A previously used offset does not get checked again in shorter text. *)
      apply t (Set_document ("Short", S.cursor 0, Some tail));
      assert (not (last_line_visible t));
      assert ((Offscreen.model t).events = []))

let expect_invalid f =
  match f () with
  | exception Invalid_argument _ -> ()
  | _ -> failwith "Expected Invalid_argument"

let test_offsets () =
  assert (R.offset tail = String.length document);
  assert (R.equal tail (R.at (String.length document)));
  assert (not (R.equal tail (R.at ~revision:1 (String.length document))));
  expect_invalid (fun () -> R.at (-1));
  if Sys.word_size > 32 then
    expect_invalid (fun () -> R.at (Int64.to_int 2_147_483_648L));
  expect_invalid (fun () ->
      with_view initial (view ~reveal:(V.const (Some (R.at 1))) ()) ignore);
  with_view initial (view ()) (fun t ->
      let inbox = Offscreen.inbox t in
      post t (Reveal (Some (R.at (String.length document + 1))));
      expect_invalid (fun () -> Offscreen.flush t);
      assert (not (App.Inbox.post inbox Noop)));
  with_view { initial with text = ""; reveal = Some (R.at 0) } (view ()) ignore

let () =
  test_initial_reveal ();
  test_repeat_and_resize ();
  test_preserve_edit ();
  test_final_text_and_selection ();
  test_offsets ();
  print_endline "BUI text reveal tests passed"
