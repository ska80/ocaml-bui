open Bui

let with_view ~init ~update widget use =
  Offscreen.with_view ~width:160 ~height:100 ~init ~update
    (Widget.column ~padding:0 ~spacing:0 [ widget ])
    use

let expect_invalid f =
  match f () with
  | exception Invalid_argument _ -> ()
  | _ -> failwith "Expected Invalid_argument"

type message = Pick of int * string | Select of int | Enable of bool

type model = { selected : int; enabled : bool; picks : (int * string) list }

let test_model () =
  let choice id label = ((id, fun () -> label), label) in
  let view =
    Widget.segmented ~orientation:Widget.Vertical ~label:"Quality"
      ~equal:(fun (a, _) (b, _) -> Int.equal a b)
      ~choices:[ choice 1 "Low"; choice 2 "Medium"; choice 3 "High" ]
      ~value:(Value.from_model (fun m -> (m.selected, fun () -> "Model")))
      ~enabled:(Value.from_model (fun m -> m.enabled))
      ~on_change:(fun (id, label) -> Pick (id, label ()))
      ()
  in
  let init = { selected = 1; enabled = true; picks = [] } in
  let update m = function
    | Pick (id, label) ->
        App.Continue { m with selected = id; picks = (id, label) :: m.picks }
    | Select selected -> App.Continue { m with selected }
    | Enable enabled -> App.Continue { m with enabled }
  in
  with_view ~init ~update view (fun t ->
      let click y = Offscreen.click t ~x:10 ~y in
      let inbox = Offscreen.inbox t in
      let post message = assert (App.Inbox.post inbox message) in
      post (Select 2);
      Offscreen.flush t;
      click 10;
      click 50;
      assert (Offscreen.model t = { init with selected = 2 });
      click 70;
      post (Enable false);
      Offscreen.flush t;
      click 30;
      assert (
        Offscreen.model t
        = { selected = 3; enabled = false; picks = [ (3, "High") ] });
      post (Select 1);
      post (Enable true);
      Offscreen.flush t;
      click 30;
      click 50;
      assert (
        Offscreen.model t
        = {
            selected = 2;
            enabled = true;
            picks = [ (2, "Medium"); (3, "High") ];
          }))

let test_validation () =
  let segmented choices value =
    Widget.segmented ~label:"" ~equal:Int.equal ~choices
      ~value:(Value.const value) ~on_change:Fun.id ()
  in
  expect_invalid (fun () -> segmented [] 1);
  expect_invalid (fun () -> segmented [ (1, "A"); (1, "B") ] 1);
  expect_invalid (fun () -> segmented [ (1, "A"); (2, "A") ] 1);
  expect_invalid (fun () -> segmented [ (1, "") ] 1);
  expect_invalid (fun () -> segmented [ (1, "A\nB") ] 1);
  let update () _ = App.Continue () in
  expect_invalid (fun () ->
      with_view ~init:() ~update (segmented [ (1, "A") ] 2) ignore);
  with_view ~init:() ~update
    (segmented [ (1, "-") ] 1)
    (fun t -> assert (Offscreen.render t > 0))

let () =
  test_model ();
  test_validation ();
  print_endline "BUI segmented control tests passed"
