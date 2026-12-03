(** Typed widget trees for BUI v0.6.0. The thread that loads this module owns
    BUI. Load it on the main thread and use [App] and [Offscreen] there. *)

val version : unit -> string
(** The version of the loaded C kit. A version mismatch raises [Failure]. *)

module Value : sig
  type ('model, 'a) t

  val const : 'a -> ('model, 'a) t
  (** Set the initial value once. Editable widgets then keep their own value. *)

  val from_model : ('model -> 'a) -> ('model, 'a) t
  (** Read a value from the model. The function must have no side effects.
      The binding reads it at mount and after each batch of input messages. *)
end

type ('model, 'msg) spec
(** A widget description. It holds no native resources. *)

module type Element = sig
  type model
  type msg

  val spec : (model, msg) spec
end

type ('model, 'msg) element =
  (module Element with type model = 'model and type msg = 'msg)

val spec : ('model, 'msg) element -> ('model, 'msg) spec
(** Use the description of a built-in element to define your own [Element]. *)

module Widget : sig
  val column :
    ?padding:int -> ?spacing:int -> ('model, 'msg) element list ->
    ('model, 'msg) element

  val row :
    ?padding:int -> ?spacing:int -> ('model, 'msg) element list ->
    ('model, 'msg) element

  val box :
    ?padding:int -> ?spacing:int -> ('model, 'msg) element list ->
    ('model, 'msg) element
  (** A column with a background and a border. The layout functions accept
      padding and spacing from 0 to 4096 pixels. Omit them for BUI defaults. *)

  val label : ('model, string) Value.t -> ('model, 'msg) element
  val separator : unit -> ('model, 'msg) element

  val button :
    ?enabled:('model, bool) Value.t -> text:string -> on_click:'msg -> unit ->
    ('model, 'msg) element

  val checkbox :
    ?enabled:('model, bool) Value.t -> label:string ->
    value:('model, bool) Value.t -> on_change:(bool -> 'msg) -> unit ->
    ('model, 'msg) element

  val slider :
    ?enabled:('model, bool) Value.t -> label:string -> min:float -> max:float ->
    value:('model, float) Value.t -> on_change:(float -> 'msg) -> unit ->
    ('model, 'msg) element
  (** The limits and their difference must be finite. [min] must be less than
      [max]. The initial and model values must be within these limits. *)

  val progress : ('model, float) Value.t -> ('model, 'msg) element
  (** The fraction must be finite and between 0 and 1, inclusive. *)
end

module App : sig
  type 'model action = Continue of 'model | Quit

  val run :
    ?gpu:bool -> title:string -> width:int -> height:int -> init:'model ->
    update:('model -> 'msg -> 'model action) -> ('model, 'msg) element -> unit
  (** Run one native window on the main thread, until it closes or [update]
      returns [Quit]. Width and height are in logical pixels (1 to 4096).
      Omit [gpu] for the BUI default. A missing window host raises [Failure].
      An exception from user code leaves the loop and frees the window. *)
end

module Offscreen : sig
  type ('model, 'msg) t

  val with_view :
    width:int -> height:int -> init:'model ->
    update:('model -> 'msg -> 'model App.action) -> ('model, 'msg) element ->
    (('model, 'msg) t -> 'a) -> 'a
  (** Mount a view without a display, at scale 1. Each dimension must be in
      1 to 4096 pixels. The view is valid only during the given function.
      Do not nest sessions or call back into the view from [update]. *)

  val model : ('model, 'msg) t -> 'model
  val render : ('model, 'msg) t -> int
  (** Draw changed regions and return their count. *)

  val rgb : ('model, 'msg) t -> bytes
  (** Render, then return a copy of the pixels as packed RGB bytes, in rows
      from top to bottom. Each pixel takes three bytes. *)

  val click : ('model, 'msg) t -> x:int -> y:int -> unit
  val drag : ('model, 'msg) t -> from:int * int -> to_:int * int -> unit
  (** Send input in raster pixels, with the origin at the top left. Each
      point must be inside the raster. After [Quit], no more input is allowed.
      If input handling raises an exception, the view becomes unusable. *)
end
