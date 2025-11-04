
/admin/user/:id

let main c =
    match c#path with
        | "admin"::xs -> admin c#derive ~path:xs
        | _           -> raise Error 404 "Resource Not Found"        

let admin c =
    match c#session#access_level with
        | Standard -> raise Error 400 "Forbidden"
        | _        -> match c#path with
                          | "user"::xs -> user c#derive ~path:xs
                          | _          -> raise Error 404 "Resource Not Found"

let user c = 
    match c#path with
        | id::[] -> 
            match c#request_method with 
                | GET  -> User.as_json (User.fetch_user_by_id id)
                | POST -> User.as_json (User.store_user_from_request c#request)
        | _ -> raise Error 404 "Resource Not Found"


type request_method = GET | POST

class context ~session:s ~path:p ~request_method:m ~request:r =
object (self)

    method path = p
    method request = r
    method request_method = m    
    method session = s

    method derive ?path =
        match path with
            | None    -> Oo.copy self
            | Some(p) -> new context ~session:s ~path:p ~request_method:m ~request:r

end;;

class request (params : (string * string) list) =
object (self)
    method param key = List.assoc key params
    method params = List.map (fun (k,_) -> k) params
end;;








