open Bui
module Inbox = App.Inbox

type message = Click | Work of int | Stop | Raise

let with_view init update use =
  let view = Widget.button ~text:"Click" ~on_click:Click () in
  Offscreen.with_view ~width:160 ~height:80 ~init ~update view use

let expect_invalid f =
  match f () with
  | exception Invalid_argument _ -> ()
  | _ -> failwith "Expected Invalid_argument"

let test_batch_order () =
  let repost = ref (fun _ -> assert false) in
  let update seen message =
    if message = Work 1 then !repost (Work 3);
    App.Continue (message :: seen)
  in
  let inbox =
    with_view [] update (fun t ->
        let inbox = Offscreen.inbox t in
        let post message = assert (Inbox.post inbox message) in
        repost := post;
        post (Work 1);
        post (Work 2);
        ignore (Offscreen.rgb t);
        assert (Offscreen.model t = []);
        Offscreen.click t ~x:10 ~y:10;
        assert (List.rev (Offscreen.model t) = [ Click; Work 1; Work 2 ]);
        Offscreen.flush t;
        let seen = Offscreen.model t in
        assert (List.rev seen = [ Click; Work 1; Work 2; Work 3 ]);
        post (Work 4);
        Offscreen.scroll t ~x:10 ~y:10 (Notches 0);
        assert (Offscreen.model t = Work 4 :: seen);
        inbox)
  in
  assert (not (Inbox.post inbox (Work 5)))

let test_thread_posting () =
  let update messages message = App.Continue (message :: messages) in
  with_view [] update (fun t ->
      let inbox = Offscreen.inbox t in
      let accepted = ref 0 in
      let producer =
        Thread.create
          (fun () ->
            for n = 1 to 100 do
              if Inbox.post inbox (Work n) then incr accepted;
              Thread.yield ()
            done)
          ()
      in
      for _ = 1 to 20 do
        Offscreen.flush t;
        Thread.yield ()
      done;
      Thread.join producer;
      Offscreen.flush t;
      assert (!accepted = 100);
      assert (
        List.rev (Offscreen.model t) = List.init 100 (fun i -> Work (i + 1))))

let test_close () =
  with_view []
    (fun events event ->
      if event = Stop then App.Quit else App.Continue (event :: events))
    (fun t ->
      let inbox = Offscreen.inbox t in
      assert (Inbox.post inbox Stop);
      assert (Inbox.post inbox (Work 1));
      Offscreen.flush t;
      assert (Offscreen.model t = []);
      ignore (Offscreen.rgb t);
      assert (not (Inbox.post inbox (Work 2)));
      expect_invalid (fun () -> Offscreen.inbox t);
      expect_invalid (fun () -> Offscreen.flush t));
  with_view ()
    (fun () _ -> raise Exit)
    (fun t ->
      let inbox = Offscreen.inbox t in
      assert (Inbox.post inbox Raise);
      (match Offscreen.flush t with
      | exception Exit -> ()
      | _ -> failwith "Expected Exit");
      assert (not (Inbox.post inbox (Work 1)));
      expect_invalid (fun () -> Offscreen.model t))

let () =
  test_batch_order ();
  test_thread_posting ();
  test_close ();
  print_endline "BUI inbox tests passed"
