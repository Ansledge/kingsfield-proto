class_name LigneButin
extends Resource

# Une ligne de butin dans un coffre : soit un objet de valeur, soit une somme d'argent.
# Un coffre peut en contenir plusieurs, pour que son ouverture fasse un petit feu d'artifice.

## Nom de l'objet (par exemple « Collier en argent »). Ignoré si la ligne est de l'argent.
@export var nom := "Collier en argent"
## Catégorie (Bijoux, Objets personnels, Vaisselle et argenterie, Livres et art...). Sert à choisir le receleur.
@export var categorie := "Bijoux"
## Rareté. Un objet unique est montré en grand avant d'être pris.
@export_enum("Camelote", "Bon marché", "Précieux", "Inestimable", "Unique") var rarete := 1
## Valeur en francs. 0 = la valeur de base de la rareté.
@export var valeur := 0
## Si c'est plus que 0, cette ligne est de l'argent (en francs) et le reste est ignoré.
@export var argent := 0
