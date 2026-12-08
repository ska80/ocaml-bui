open Bui
module V = Value
module W = Widget

let render text =
  Offscreen.with_view ~width:200 ~height:40 ~init:()
    ~update:(fun () () -> App.Continue ())
    (W.label (V.const text))
    Offscreen.rgb

let test_constants () =
  let maps = ref 0 and combinations = ref 0 in
  let value =
    V.map
      (fun n ->
        incr maps;
        string_of_int n)
      (V.const 4)
  in
  let value =
    V.map2
      (fun left right ->
        incr combinations;
        left ^ right)
      value (V.const "!")
  in
  assert (!maps = 1 && !combinations = 1);
  let expected = render "4!" in
  Offscreen.with_view ~width:200 ~height:40 ~init:()
    ~update:(fun () () -> App.Continue ())
    (W.label value)
    (fun t ->
      assert (Bytes.equal expected (Offscreen.rgb t));
      assert (App.Inbox.post (Offscreen.inbox t) ());
      Offscreen.flush t;
      assert (Bytes.equal expected (Offscreen.rgb t));
      assert (!maps = 1 && !combinations = 1))

let test_map2_cases () =
  let combine left right =
    Printf.sprintf "%d + %d = %d" left right (left + right)
  in
  let left = V.from_model (fun n -> n + 1)
  and right = V.from_model (fun n -> n * 2) in
  let cases =
    [
      (V.map2 combine (V.const 2) (V.const 4), fun _ -> combine 2 4);
      (V.map2 combine (V.const 2) right, fun n -> combine 2 (n * 2));
      (V.map2 combine left (V.const 4), fun n -> combine (n + 1) 4);
      (V.map2 combine left right, fun n -> combine (n + 1) (n * 2));
    ]
  in
  List.iter
    (fun (value, expected) ->
      let before = render (expected 3) and after = render (expected 5) in
      Offscreen.with_view ~width:200 ~height:40 ~init:3
        ~update:(fun _ n -> App.Continue n)
        (W.label value)
        (fun t ->
          assert (Bytes.equal before (Offscreen.rgb t));
          assert (App.Inbox.post (Offscreen.inbox t) 5);
          Offscreen.flush t;
          assert (Bytes.equal after (Offscreen.rgb t))))
    cases

let test_model_reads () =
  let reads = ref 0 and maps = ref 0 in
  let source =
    V.from_model (fun n ->
        incr reads;
        n)
  in
  let value =
    V.map
      (fun n ->
        incr maps;
        string_of_int n)
      source
  in
  assert (!reads = 0 && !maps = 0);
  let label = W.label value in
  Offscreen.with_view ~width:200 ~height:40 ~init:3
    ~update:(fun _ n -> App.Continue n)
    (W.column ~spacing:0 [ label; label ])
    (fun t ->
      assert (!reads = 2 && !maps = 2);
      ignore (Offscreen.rgb t);
      assert (!reads = 2 && !maps = 2);
      assert (App.Inbox.post (Offscreen.inbox t) 3);
      Offscreen.flush t;
      assert (!reads = 4 && !maps = 4);
      assert (App.Inbox.post (Offscreen.inbox t) 5);
      Offscreen.flush t;
      assert (!reads = 6 && !maps = 6))

let test_constant_editing () =
  let value =
    V.map2 ( ^ ) (V.map String.uppercase_ascii (V.const "ab")) (V.const "!")
  in
  let update seen = function
    | `Edit text -> App.Continue (text :: seen)
    | `Refresh -> App.Continue seen
  in
  Offscreen.with_view ~width:200 ~height:40 ~init:[] ~update
    (W.column [ W.text_input ~value ~on_change:(fun text -> `Edit text) () ])
    (fun t ->
      Offscreen.click t ~x:12 ~y:10;
      Offscreen.keys t [ End; Text "x" ];
      assert (Offscreen.model t = [ "AB!x" ]);
      assert (App.Inbox.post (Offscreen.inbox t) `Refresh);
      Offscreen.flush t;
      Offscreen.keys t [ Text "y" ];
      assert (Offscreen.model t = [ "AB!xy"; "AB!x" ]))

exception Derived_failure

let expect_failure f =
  match f () with
  | exception Derived_failure -> ()
  | _ -> failwith "Expected a derived value to raise"

let test_exceptions () =
  expect_failure (fun () ->
      V.map (fun () -> raise Derived_failure) (V.const ()));
  expect_failure (fun () ->
      V.map2 (fun () () -> raise Derived_failure) (V.const ()) (V.const ()));
  let value =
    V.map2
      (fun n offset ->
        if n < 0 then raise Derived_failure else string_of_int (n + offset))
      (V.from_model Fun.id) (V.const 1)
  in
  let with_view init use =
    Offscreen.with_view ~width:200 ~height:40 ~init
      ~update:(fun _ n -> App.Continue n)
      (W.label value) use
  in
  expect_failure (fun () -> with_view (-1) ignore);
  with_view 0 (fun t ->
      assert (App.Inbox.post (Offscreen.inbox t) (-1));
      expect_failure (fun () -> Offscreen.flush t);
      match Offscreen.rgb t with
      | exception Invalid_argument _ -> ()
      | _ -> failwith "A failed projection must invalidate the view");
  ignore (render "A later session still works")

let () =
  test_constants ();
  test_map2_cases ();
  test_model_reads ();
  test_constant_editing ();
  test_exceptions ();
  print_endline "BUI value tests passed"
