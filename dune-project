(lang dune 3.25)

(name bui)

(version 1.0.0)

(source
 (github ska80/ocaml-bui))

(authors "ocaml-bui contributors")

(maintainers "ocaml-bui contributors")

(license GPL-3.0-or-later)

(generate_opam_files true)

(package
 (name bui)
 (synopsis "Typed, declarative OCaml 5 bindings to the BUI C kit")
 (description
  "Build BUI widget trees with first-class modules and handle input with typed\nmessages. Build the BUI v0.6.0 shared C kit before installing this package.\nSee docs/build.md.")
 (depends
  (ocaml
   (and
    (>= 5.5.2)
    (< 6.0)))
  (dune-configurator
   (and
    :build
    (>= 3.25.0)))
  (conf-pkg-config :build)
  (qcheck-core
   (and
    :with-test
    (>= 0.25)))))
