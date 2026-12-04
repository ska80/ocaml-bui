open Bui

let with_files ?(second_name = "second.bin") use =
  let dir = Filename.temp_file "bui-browser-" "" in
  Sys.remove dir;
  Unix.mkdir dir 0o700;
  let dir = Unix.realpath dir in
  let first = Filename.concat dir "first.TXT" in
  let second = Filename.concat dir second_name in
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

let test_multiple_results () =
  (* Use a newline in a long filename to exercise the path separator and
     growth of the text buffer while two choices are queued. *)
  let second_name = "second\n" ^ String.make 180 'x' ^ ".bin" in
  with_files ~second_name (fun directory first second ->
      let view = Widget.file_browser_multiple ~directory ~on_result:Fun.id () in
      let update results result = App.Continue (result :: results) in
      let select_all = Shortcut.make (Shortcut.Letter 'a') in
      let clear_all = Shortcut.make ~alt:true (Shortcut.Letter 'a') in
      Offscreen.with_view ~width:620 ~height:380 ~init:[] ~update view (fun t ->
          Offscreen.click t ~x:360 ~y:160;
          Offscreen.keys t [ Chord select_all ];
          assert (Offscreen.model t = []);
          Offscreen.keys t [ Enter; Chord clear_all; End; Enter; Escape ];
          assert (
            List.rev (Offscreen.model t)
            = [ Some [ first; second ]; Some [ second ]; None ])))

let test_directory_results () =
  with_files (fun directory _ _ ->
      let child = Filename.concat directory "child" in
      Unix.mkdir child 0o700;
      Fun.protect
        ~finally:(fun () -> Unix.rmdir child)
        (fun () ->
          let view = Widget.directory_browser ~directory ~on_result:Fun.id () in
          let update results result = App.Continue (result :: results) in
          Offscreen.with_view ~width:620 ~height:380 ~init:[] ~update view
            (fun t ->
              Offscreen.click t ~x:360 ~y:160;
              (* Accept without a selection chooses the current directory.
                 End picks the child because the files are not listed. *)
              Offscreen.keys t [ Enter; End; Enter; Escape ];
              assert (
                List.rev (Offscreen.model t)
                = [ Some directory; Some child; None ]))))

let test_save_results () =
  with_files (fun directory first _ ->
      let contents = "Keep this content.\n" in
      Out_channel.with_open_bin first (fun out -> output_string out contents);
      let suggested_name = "new.name" in
      let target = Filename.concat directory suggested_name in
      let filters = [ File_filter.extensions ~label:"Text files" [ "txt" ] ] in
      let view =
        Widget.save_file_browser ~directory ~suggested_name ~filters
          ~on_result:Fun.id ()
      in
      let update results result = App.Continue (result :: results) in
      Offscreen.with_view ~width:620 ~height:380 ~init:[] ~update view (fun t ->
          Offscreen.click t ~x:360 ~y:160;
          Offscreen.keys t [ Enter; End; Enter; Escape ];
          assert (
            List.rev (Offscreen.model t) = [ Some target; Some first; None ]));
      assert (not (Sys.file_exists target));
      assert (In_channel.with_open_bin first In_channel.input_all = contents))

let test_filters () =
  with_files (fun directory first second ->
      let filters =
        [
          File_filter.extensions ~label:"Text files" [ "tar.gz"; ".txt" ];
          File_filter.all ();
        ]
      in
      let view = Widget.file_browser ~directory ~filters ~on_result:Fun.id () in
      let update results result = App.Continue (result :: results) in
      Offscreen.with_view ~width:620 ~height:380 ~init:[] ~update view (fun t ->
          let choose_last () =
            Offscreen.click t ~x:360 ~y:160;
            Offscreen.keys t [ End; Enter ]
          in
          choose_last ();
          assert (Offscreen.model t = [ Some first ]);
          (* The suffix filter limits the list, not the filename field. *)
          let select_all = Shortcut.make ~ctrl:true (Shortcut.Letter 'a') in
          Offscreen.click t ~x:250 ~y:359;
          Offscreen.keys t [ Chord select_all; Text (Filename.basename second) ];
          Offscreen.click t ~x:570 ~y:359;
          assert (Offscreen.model t = [ Some second; Some first ]);
          Offscreen.click t ~x:390 ~y:359;
          Offscreen.keys t [ Down; Enter ];
          assert (Offscreen.model t = [ Some second; Some first ]);
          choose_last ();
          assert (Offscreen.model t = [ Some second; Some second; Some first ])))

let expect_invalid f =
  match f () with
  | exception Invalid_argument _ -> ()
  | _ -> failwith "Expected Invalid_argument"

let test_invalid_filters () =
  let extensions = File_filter.extensions ~label:"Text files" in
  List.iter
    (fun suffixes -> expect_invalid (fun () -> extensions suffixes))
    [ []; [ "" ]; [ "*" ]; [ "tar..gz" ]; [ "some/path" ]; [ "jpg png" ] ];
  expect_invalid (fun () -> File_filter.all ~label:"Bad\tlabel" ());
  expect_invalid (fun () -> File_filter.all ~label:"-" ());
  expect_invalid (fun () ->
      Widget.file_browser
        ~filters:
          [ extensions [ "txt" ]; File_filter.all ~label:"Text files" () ]
        ~on_result:Fun.id ())

let test_invalid_save_names () =
  List.iter
    (fun suggested_name ->
      expect_invalid (fun () ->
          Widget.save_file_browser ~suggested_name ~on_result:Fun.id ()))
    [
      "";
      ".";
      "..";
      "sub/file";
      "sub\\file";
      "~file";
      "two\nlines";
      "a\000b";
      String.make 4096 'a';
    ]

let () =
  expect_invalid (fun () ->
      Widget.file_browser ~directory:"bad\000path" ~on_result:Fun.id ());
  expect_invalid (fun () ->
      Widget.file_browser ~directory:(String.make 4096 'a') ~on_result:Fun.id ());
  let bookmarks = Sys.getenv "BUI_BOOKMARKS" in
  assert (bookmarks <> "" && not (Sys.file_exists bookmarks));
  test_results ();
  test_multiple_results ();
  test_directory_results ();
  test_save_results ();
  test_filters ();
  test_invalid_filters ();
  test_invalid_save_names ();
  assert (not (Sys.file_exists bookmarks));
  print_endline "BUI file browser tests passed"
