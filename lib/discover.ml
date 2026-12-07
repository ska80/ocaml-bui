module C = Configurator.V1

let write_flags cflags libs =
  C.Flags.write_sexp "c_flags.sexp" cflags;
  C.Flags.write_sexp "c_library_flags.sexp" libs

let flags_for_prefix prefix =
  let include_dir = Filename.concat prefix "include" in
  let lib_dir = Filename.concat prefix "lib" in
  let headers = [ "BUI_kit.h"; "GPU_raster.h"; "GPU_backend_sink.h" ] in
  if
    List.for_all
      (fun header -> Sys.file_exists (Filename.concat include_dir header))
      headers
    && Sys.file_exists (Filename.concat lib_dir "libbui_kit.so")
  then (
    (* ocamlmklib uses shell words, but native linking takes separate arguments. *)
    let safe_link_path = function
      | 'a' .. 'z' | 'A' .. 'Z' | '0' .. '9' | '/' | '.' | '-' | '_' | '+' ->
          true
      | _ -> false
    in
    if not (String.for_all safe_link_path lib_dir) then
      C.die
        "The kit library path %S contains characters that the link commands \
         cannot handle. Set BUI_KIT_PREFIX to an absolute symlink to the kit \
         whose path uses only letters, digits, /, ., -, _, and +."
        lib_dir;
    Some
      ( [ "-I" ^ include_dir ],
        [ "-L" ^ lib_dir; "-lbui_kit"; "-Wl,-rpath," ^ lib_dir ] ))
  else None

let local_kit () =
  match Sys.getenv_opt "BUI_KIT_PREFIX" with
  | Some prefix when prefix <> "" -> (
      if Filename.is_relative prefix then
        C.die "BUI_KIT_PREFIX must be an absolute path.";
      match flags_for_prefix prefix with
      | Some _ as flags -> flags
      | None ->
          C.die
            "BUI_KIT_PREFIX=%S does not contain the C kit headers and shared \
             library. Use the prefix created by ./scripts/build-bui.sh."
            prefix)
  | _ -> (
      (* Dune actions run in the build tree or a sandbox, not the source tree. *)
      match Sys.getenv_opt "DUNE_SOURCEROOT" with
      | None | Some "" -> None
      | Some root -> flags_for_prefix (Filename.concat root ".bui/prefix"))

let installed_kit c =
  let pc =
    match C.Pkg_config.get c with
    | Some pc -> pc
    | None ->
        C.die "Install pkg-config to find a separately installed BUI C kit."
  in
  match
    C.Pkg_config.query_expr_err pc ~package:"bui-kit" ~expr:"bui-kit = 0.6.0"
  with
  | Ok { cflags; libs } -> write_flags cflags libs
  | Error error ->
      C.die
        "BUI v0.6.0 was not found. Run ./scripts/build-bui.sh in your original \
         checkout. For a build from copied sources, set BUI_KIT_PREFIX to the \
         absolute path to that checkout's .bui/prefix. For a separate kit, set \
         PKG_CONFIG_PATH to the directory with bui-kit.pc. See docs/build.md.\n\
         %s"
        error

let () =
  C.main ~name:"bui" (fun c ->
      match local_kit () with
      | Some (cflags, libs) -> write_flags cflags libs
      | None -> installed_kit c)
