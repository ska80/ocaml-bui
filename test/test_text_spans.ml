open Bui
module V = Value
module W = Widget
module Span = Text_span

let red = Color.rgb ~r:1. ~g:0. ~b:0.

let blue = Color.rgb ~r:0. ~g:0. ~b:1.

let mark ~first ~last = Span.make ~background:red ~first ~last ()

let styles = [ mark ~first:2 ~last:3 ]

let expect_invalid f =
  match f () with
  | exception Invalid_argument _ -> ()
  | _ -> failwith "Expected Invalid_argument"

let frame t =
  Offscreen.move_pointer t ~x:1 ~y:105;
  Offscreen.rgb t

let with_view ~value ~spans ~init ~update use =
  let editor =
    W.text_area ~rows:3 ~value ~spans ~on_change:(fun text -> `Text text) ()
  in
  Offscreen.with_view ~theme:(V.const Theme.Dark) ~width:240 ~height:110 ~init
    ~update (W.column [ editor ]) use

let paint text spans =
  with_view ~value:(V.const text) ~spans:(V.const spans) ~init:()
    ~update:(fun () _ -> App.Continue ())
    frame

let test_rendering () =
  let text = "éclair\n日本語" in
  let first = Span.make ~foreground:red ~first:0 ~last:2 () in
  let second = Span.make ~foreground:blue ~first:0 ~last:2 () in
  let background = mark ~first:0 ~last:(String.length text) in
  let plain = paint text [] in
  let blue_frame = paint text [ second ] in
  let marked_frame = paint text [ background ] in
  assert (not (Bytes.equal blue_frame plain));
  assert (not (Bytes.equal marked_frame plain));
  assert (not (Bytes.equal (paint text [ first ]) blue_frame));
  assert (Bytes.equal (paint text [ first; second ]) blue_frame);
  let both = Span.make ~foreground:blue ~background:red ~first:0 ~last:2 () in
  assert (
    Bytes.equal (paint text [ both ])
      (paint text [ mark ~first:0 ~last:2; second ]));
  assert (Span.range both = (0, 2));
  assert (Option.equal Color.equal (Span.foreground both) (Some blue));
  assert (Option.equal Color.equal (Span.background both) (Some red));
  assert (
    Span.equal both
      (Span.make ~foreground:blue ~background:red ~first:0 ~last:2 ()))

type model = { text : string; spans : Span.t list; edits : string list }

let initial = { text = "éAB"; spans = styles; edits = [] }

let value = V.from_model (fun m -> m.text)

let projected = V.from_model (fun m -> m.spans)

let update ?(accept = true) model = function
  | `Text text ->
      App.Continue
        {
          model with
          text = (if accept then text else model.text);
          edits = text :: model.edits;
        }
  | `Replace text -> App.Continue { model with text }
  | `Style spans -> App.Continue { model with spans }

let apply t message =
  assert (App.Inbox.post (Offscreen.inbox t) message);
  Offscreen.flush t

let edit t keys =
  Offscreen.click t ~x:3 ~y:10;
  Offscreen.keys t ((Offscreen.Right :: keys) @ [ Offscreen.Escape ])

let test_model_spans_after_edits () =
  (* Inserting at the start of a span moves its native range. The projected
     range stays at the old offsets, now on the inserted character. *)
  let edited = paint "éxAB" styles in
  let shifted = paint "éxAB" [ mark ~first:3 ~last:4 ] in
  let replacement = "éBC" in
  let replaced = paint replacement styles in
  let plain = paint replacement [] in
  assert (not (Bytes.equal edited shifted));
  with_view ~value ~spans:projected ~init:initial ~update:(update ~accept:true)
    (fun t ->
      edit t [ Text "x"; Text "y"; Backspace ];
      assert (Bytes.equal (frame t) edited);
      let edits = [ "éxAB"; "éxyAB"; "éxAB" ] in
      assert ((Offscreen.model t).edits = edits);
      apply t (`Replace replacement);
      assert (Bytes.equal (frame t) replaced);
      apply t (`Style []);
      assert (Bytes.equal (frame t) plain);
      apply t (`Style styles);
      assert (Bytes.equal (frame t) replaced);
      assert ((Offscreen.model t).edits = edits))

let test_rejected_edit () =
  let before = paint initial.text styles in
  with_view ~value ~spans:projected ~init:initial ~update:(update ~accept:false)
    (fun t ->
      edit t [ Text "X" ];
      assert (Offscreen.model t = { initial with edits = [ "éXAB" ] });
      assert (Bytes.equal (frame t) before))

let test_constant_spans () =
  let shifted = paint "éxAB" [ mark ~first:3 ~last:4 ] in
  let plain = paint "éBC" [] in
  with_view ~value ~spans:(V.const styles) ~init:initial
    ~update:(update ~accept:true) (fun t ->
      edit t [ Text "x" ];
      assert (Bytes.equal (frame t) shifted);
      apply t (`Replace "éBC");
      assert (Bytes.equal (frame t) plain))

let test_native_undo () =
  let undo = Offscreen.Chord (Shortcut.make ~ctrl:true (Letter 'z')) in
  let check spans expected =
    with_view ~value ~spans ~init:initial ~update:(update ~accept:true)
      (fun t ->
        edit t [ Text "x" ];
        Offscreen.keys t [ undo ];
        assert ((Offscreen.model t).edits = [ initial.text; "éxAB" ]);
        assert (Bytes.equal (frame t) expected))
  in
  check (V.const styles) (paint initial.text []);
  check projected (paint initial.text styles)

let test_validation () =
  expect_invalid (fun () -> Span.make ~first:0 ~last:1 ());
  expect_invalid (fun () -> mark ~first:(-1) ~last:1);
  expect_invalid (fun () -> mark ~first:2 ~last:1);
  expect_invalid (fun () -> mark ~first:1 ~last:1);
  if Sys.word_size > 32 then
    expect_invalid (fun () -> mark ~first:0 ~last:(Int64.to_int 2_147_483_648L));
  expect_invalid (fun () -> paint "é🙂" [ mark ~first:1 ~last:2 ]);
  expect_invalid (fun () -> paint "é🙂" [ mark ~first:2 ~last:3 ]);
  expect_invalid (fun () -> paint "é🙂" [ mark ~first:0 ~last:7 ]);
  expect_invalid (fun () ->
      paint "éAB" (List.init 4097 (fun _ -> List.hd styles)));
  with_view ~value ~spans:projected ~init:initial ~update:(update ~accept:true)
    (fun t ->
      let inbox = Offscreen.inbox t in
      assert (App.Inbox.post inbox (`Replace "é"));
      expect_invalid (fun () -> Offscreen.flush t);
      assert (not (App.Inbox.post inbox (`Style []))))

let () =
  test_rendering ();
  test_model_spans_after_edits ();
  test_rejected_edit ();
  test_constant_spans ();
  test_native_undo ();
  test_validation ();
  print_endline "BUI text span tests passed"
