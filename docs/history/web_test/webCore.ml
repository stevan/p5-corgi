
exception Dispatch_failed;;

module Response = 
struct

    type t = Response            of int * string
           | ResponseWithHeaders of int * (string * string) list * string;;

    (* creation *)
    let create ?headers code body =
        match headers with
            | None    -> Response(code, body)
            | Some(h) -> ResponseWithHeaders(code, h, body)

    (* accessors *)
    let get_code r = 
        match r with
            | Response(c,_)              -> c
            | ResponseWithHeaders(c,_,_) -> c

    let get_body r = 
        match r with
            | Response(_,s)              -> s
            | ResponseWithHeaders(_,_,s) -> s
            
    let get_headers r =
        match r with
            | Response(_,_)              -> [("Content-type", "text/html")]
            | ResponseWithHeaders(_,h,_) -> h        

end;;

module Request =
struct

    type path   = Path   of string list;;
    type params = Params of (string * string) list;;

    type t = Request  of path * params;;

    (* creation *)
    let create path params =
        let p = (Str.split (Str.regexp_string "/") path) in
        Request(Path(p), Params(params))

    (* conversions *)
    let get_path_as_string = function Request(Path(p),_) -> (String.concat "/" p)
    let get_path_as_list   = function Request(Path(p),_) -> p

    let get_params_as_pair_list = function Request(_,Params(p)) -> p
    let get_params_as_string    = function Request(_,Params(p)) -> 
        (String.concat "&" (List.map (fun (k,v) -> k ^ "=" ^ v) p))


    (* param fetching *)
    let get_param_for r ~key = 
        try 
            List.assoc key (get_params_as_pair_list r)
        with 
            _ -> ""
        
    let get_all_params_for r ~key = 
        let rec f ps acc =
            match ps with
                | []        -> acc                
                | (k,v)::xs -> if k = key then 
                                   f xs (v::acc)
                               else
                                   f xs acc
        in f (get_params_as_pair_list r) []

    (* path reconstruction *)
    let get_full_path_as_string req = 
        let q = (get_params_as_string req) in
        if q = "" then 
            (get_path_as_string req)
        else 
            (get_path_as_string req) ^ "?" ^ q

end;;
