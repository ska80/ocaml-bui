open Bui

let with_files use =
  let dir = Filename.temp_file "bui-browser-" "" in
  Sys.remove dir;
  Unix.mkdir dir 0o700;
  let dir = Unix.realpath dir in
  let first = Filename.concat dir "first.txt" in
  let second = Filename.concat dir "second.txt" in
  Fun.protect
    ~finally:(fun () ->
      List.iter
        (fun path -> if Sys.file_exists path then Sys.remove path)
        [ first; second ];
      Unix.rmdir dir)
    (fun () ->
      List.iter
        (fun path -> Out_channel.with_open_bin path ignore)
        [ first; second ];
      use dir first second)

let test_results () =
  with_files (fun directory first second ->
      let view = Widget.file_browser ~directory ~on_result:Fun.id () in
      let update results result = App.Continue (result :: results) in
      Offscreen.with_view ~width:620 ~height:380 ~init:[] ~update view (fun t ->
          (* Put the pointer over the list, below the fixture's rows. *)
          Offscreen.click t ~x:360 ~y:160;
          Offscreen.keys t [ Home; Down ];
          assert (Offscreen.model t = []);
          (* BUI replaces the stored path on the second Open. The queued
             first result still refers to the first file. *)
          Offscreen.keys t [ Enter; End; Enter; Escape ];
          assert (
            List.rev (Offscreen.model t) = [ Some first; Some second; None ])))

let expect_invalid f =
  match f () with
  | exception Invalid_argument _ -> ()
  | _ -> failwith "Expected Invalid_argument"

let () =
  expect_invalid (fun () ->
      Widget.file_browser ~directory:"bad\000path" ~on_result:Fun.id ());
  expect_invalid (fun () ->
      Widget.file_browser ~directory:(String.make 4096 'a') ~on_result:Fun.id ());
  let bookmarks = Sys.getenv "BUI_BOOKMARKS" in
  assert (bookmarks <> "" && not (Sys.file_exists bookmarks));
  test_results ();
  assert (not (Sys.file_exists bookmarks));
  print_endline "BUI file browser tests passed"
