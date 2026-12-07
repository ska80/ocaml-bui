open Bui

let width, height = (640, 480)

let cells = 48

let warmup = 32

let view =
  let labels =
    List.init cells (fun i ->
        let title = Printf.sprintf "Item %02d" (i + 1) in
        Widget.label (Value.from_model (fun _ -> title)))
  in
  Widget.column ~padding:8 ~spacing:4
    [
      Widget.label
        (Value.from_model (fun active -> if active then "Working" else "Ready"));
      Widget.progress
        (Value.from_model (fun active -> if active then 0.75 else 0.25));
      Widget.grid ~columns:4 labels;
    ]

let backend =
  match Sys.backend_type with
  | Sys.Native -> "native"
  | Sys.Bytecode -> "bytecode"
  | Sys.Other name -> name

let iterations () =
  let count = ref 2000 in
  let set_count n =
    if n < 1 then raise (Arg.Bad "Iteration count must be positive");
    count := n
  in
  Arg.parse
    [
      ( "--iterations",
        Arg.Int set_count,
        "N Operations per workload (default: 2000)" );
    ]
    (fun _ -> raise (Arg.Bad "Unexpected positional argument"))
    "Usage: offscreen_bench [--iterations N]";
  !count

let measure count label run =
  Gc.full_major ();
  let allocated = Gc.allocated_bytes () in
  let started = Sys.time () in
  for _ = 1 to count do
    run ()
  done;
  let elapsed = Sys.time () -. started in
  let bytes = Gc.allocated_bytes () -. allocated in
  let n = float_of_int count in
  Printf.printf "%-24s %12.3f %16.1f\n%!" label
    (elapsed *. 1e6 /. n)
    (bytes /. n)

let () =
  let count = iterations () in
  Printf.printf "BUI %s, OCaml %s (%s, %d-bit)\n" (version ()) Sys.ocaml_version
    backend Sys.word_size;
  Printf.printf "%dx%d raster, %d grid labels, %d iterations per workload\n"
    width height cells count;
  Printf.printf "%-24s %12s %16s\n" "Workload" "CPU us/op" "OCaml bytes/op";
  Offscreen.with_view ~theme:(Value.const Theme.Dark) ~width ~height ~init:false
    ~update:(fun active () -> App.Continue (not active))
    view
    (fun t ->
      let inbox = Offscreen.inbox t in
      let step () =
        if not (App.Inbox.post inbox ()) then failwith "Benchmark inbox closed.";
        Offscreen.flush t
      in
      let render () = ignore (Offscreen.render t) in
      render ();
      for _ = 1 to warmup do
        step ();
        if Offscreen.render t = 0 then
          failwith "The model update did not redraw."
      done;
      if Offscreen.render t <> 0 then failwith "The view did not become clean.";
      if Bytes.length (Offscreen.rgb t) <> width * height * 3 then
        failwith "The frame copy has the wrong size.";
      measure count "Clean render" render;
      measure count "Post + flush" step;
      render ();
      measure count "Post + flush + render" (fun () ->
          step ();
          render ());
      measure count "Clean RGB copy" (fun () -> ignore (Offscreen.rgb t)))
