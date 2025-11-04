

SRC = webCore.ml validators.ml webFramework.ml

all: 
	ocamlfind ocamlc -package http -package extlib -a -o webFramework.cma $(SRC);\
    ocamlfind ocamlc -package http -package extlib webFramework.cma -c my_blog.ml;\
    ocamlfind ocamlc -o test -package http -package str -package extlib webFramework.cma -linkpkg my_blog.cmo;

clean:
	rm -f *.cmo *.cmx *.o *.cmi *.cma *.cmxa *.a test
