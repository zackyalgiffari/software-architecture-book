// Kompilasi satu bab saja: make bab N=07
#import "template.typ": *
#show: buku
#let berkas = sys.inputs.at("bab")
#let nomor = int(berkas.split("/").last().slice(0, 2))
#counter(heading).update(nomor - 1)
#include berkas
