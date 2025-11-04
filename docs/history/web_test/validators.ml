(*
* -------------------------------------------------------------------
* Validators
* -------------------------------------------------------------------    
* this is a utility module, which can be used with a functor to 
* provide some basic features which a web dispatcher/controller 
* would need.
*)

let is_valid_date ?y ?m ?d () = 
    try
        let check_year = function 
            | None       -> true
            | Some(year) -> ((int_of_string year) > 1900)
        in
        let check_month = function 
            | None        -> true
            | Some(month) -> ((int_of_string month) > 1 && 
                              (int_of_string month) < 13)
        in
        let check_day = function 
            | None      -> true
            | Some(day) -> ((int_of_string day) > 1 && 
                            (int_of_string day) < 32)
        in                                              
        (check_year  y) &&  
        (check_month m) &&
        (check_day   d)                                
    with 
      _ -> false