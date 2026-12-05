-- ══════════════════════════════════════════════════════════════════
-- BANQUE FANTÔME : le fil d'actu (journal du projet, façon blog)
-- Écrit le 2026-10-04, à la demande de Jiiji : « un fil d'actu façon blog
-- en utilisant les images de la banque fantôme, comme ça on va pouvoir
-- suivre le projet ».
--
-- À coller dans Supabase → SQL Editor → Run. ADDITIF et rejouable :
-- une table neuve, un bucket neuf, rien de ce qui existe n'est modifié.
--
--   • tout le monde lit les nouvelles publiées ;
--   • seul le banquier (profiles.role = 'banquier') écrit, publie, modifie,
--     supprime, et voit les brouillons ;
--   • les photos envoyées depuis le site vont dans le bucket public « actus » ;
--     les photos livrées avec le site sont référencées par « images/actu/... ».
-- ══════════════════════════════════════════════════════════════════

-- 1. Qui est banquier (sert aux règles d'accès ci-dessous)
create or replace function bf_est_banquier() returns boolean
language sql stable security definer set search_path = public as $$
  select exists (select 1 from profiles where id = auth.uid() and role = 'banquier')
$$;
grant execute on function bf_est_banquier() to anon, authenticated;

-- 2. La table des nouvelles
create table if not exists actus (
  id          uuid primary key default gen_random_uuid(),
  created_at  timestamptz not null default now(),
  date_actu   date not null default current_date,       -- date affichée (celle de l'événement)
  titre       text not null check (length(trim(titre)) between 1 and 160),
  texte       text,
  images      text[] not null default '{}',             -- chemins dans le bucket « actus » ou « images/actu/... »
  publie      boolean not null default false,           -- false = brouillon, visible du seul banquier
  auteur      uuid references auth.users(id) on delete set null default auth.uid()
);
create index if not exists actus_date_idx on actus (date_actu desc, created_at desc);

alter table actus enable row level security;
drop policy if exists actus_lecture on actus;
create policy actus_lecture on actus for select using (publie or bf_est_banquier());
drop policy if exists actus_ajout on actus;
create policy actus_ajout on actus for insert to authenticated with check (bf_est_banquier());
drop policy if exists actus_modif on actus;
create policy actus_modif on actus for update to authenticated using (bf_est_banquier()) with check (bf_est_banquier());
drop policy if exists actus_suppr on actus;
create policy actus_suppr on actus for delete to authenticated using (bf_est_banquier());

grant select on actus to anon, authenticated;
grant insert, update, delete on actus to authenticated;

-- 3. Le rangement des photos envoyées depuis le site
insert into storage.buckets (id, name, public) values ('actus', 'actus', true) on conflict (id) do nothing;

drop policy if exists actus_photos_ajout on storage.objects;
create policy actus_photos_ajout on storage.objects for insert to authenticated
  with check (bucket_id = 'actus' and bf_est_banquier());
drop policy if exists actus_photos_suppr on storage.objects;
create policy actus_photos_suppr on storage.objects for delete to authenticated
  using (bucket_id = 'actus' and bf_est_banquier());

-- 4. Les premiers brouillons (photos de Bureau\Banque_Fantome, réduites et livrées
--    avec le site dans public/images/actu/). Textes à relire par Jiiji avant publication.
insert into actus (date_actu, titre, texte, images, publie, auteur)
select v.date_actu, v.titre, v.texte, v.images, false, null
from (values
  (date '2026-03-26', 'Les billets passent sous cadre',
   'Premiers billets dessinés mis sous verre, par trois, comme des œuvres. Un billet encadré ne circule plus : il attend qu''on lui donne une valeur.',
   array['images/actu/2026-03-26-1.jpg', 'images/actu/2026-03-26-2.jpg', 'images/actu/2026-03-26-3.jpg', 'images/actu/2026-03-26-4.jpg']),
  (date '2026-04-25', 'Expo 3A : les liasses',
   'Une table couverte de liasses, bandes jaunes, rangées comme dans un coffre. On en soulève une : dedans, des billets dessinés à la main. Aux murs : « Ouvrez un compte aujourd''hui », « Offrez-vous de la monnaie ».',
   array['images/actu/2026-04-25-1.jpg', 'images/actu/2026-04-25-2.jpg', 'images/actu/2026-04-25-3.jpg', 'images/actu/2026-04-25-4.jpg', 'images/actu/2026-04-25-5.jpg']),
  (date '2026-06-27', 'La banque s''installe',
   'Montage de l''espace : l''affiche « Be rich, create your monnaie », les dessins au mur, et une monnaie de pièces jaunes posées une à une.',
   array['images/actu/2026-06-27-1.jpg', 'images/actu/2026-06-27-2.jpg', 'images/actu/2026-06-27-3.jpg', 'images/actu/2026-06-27-4.jpg']),
  (date '2026-09-29', 'Le guichet est ouvert',
   'Tablettes lumineuses, imprimante à billets, valise pleine, coffre rouge et le site en direct sur l''écran : on dessine sa monnaie, on la fait créditer, on la dépense au market.',
   array['images/actu/2026-09-29-1.jpg', 'images/actu/2026-09-29-2.jpg', 'images/actu/2026-09-29-3.jpg', 'images/actu/2026-09-29-4.jpg', 'images/actu/2026-09-29-5.jpg', 'images/actu/2026-09-29-6.jpg'])
) as v(date_actu, titre, texte, images)
where not exists (select 1 from actus a where a.titre = v.titre);

-- 5. À faire UNE fois, pour que Jiiji puisse publier (remplacer le pseudo) :
--   begin;
--   select set_config('bf.interne', '1', true);
--   update profiles set role = 'banquier' where pseudo = 'PSEUDO_DE_JIIJI';
--   commit;

-- 6. Brouillon ajouté le 2026-10-04 (atelier du 25/09, mains et billets seulement, pas de visages)
insert into actus (date_actu, titre, texte, images, publie, auteur)
select date '2026-09-25', 'Premier atelier au Quadrilatère : on fait du bifton',
       'Premier atelier de la Banque Fantôme au Quadrilatère. Feutres, crayons, une grande table : chacun dessine ses billets.',
       array['images/actu/2026-09-25-1.jpg', 'images/actu/2026-09-25-2.jpg', 'images/actu/2026-09-25-3.jpg'], false, null
where not exists (select 1 from actus where titre = 'Premier atelier au Quadrilatère : on fait du bifton');

-- 7. Six actus ajoutées le 2026-10-12 vers 21 h, publiées (photos de
--    Bureau\Banque_Fantome\04_photos\actu-1 à actu-6). Visages des enfants et des
--    participants du Quadrilatère couverts de fleurs ; EHPAD et GEM laissés tels quels,
--    à la demande de Jiiji. La première photo de chaque actu est celle de la lettre.
insert into actus (date_actu, titre, texte, images, publie, auteur)
select v.date_actu, v.titre, v.texte, v.images, true, null
from (values
  (date '2026-10-06', 'École Simone-Veil, Bresles : la monnaie des CM1',
   'Une matinée avec les CM1 du groupe scolaire Simone-Veil, à Bresles. Chacun reçoit sa planche de billets, du 5 au 200, et la remplit comme il l''entend : un cœur, une bouche, une pyramide avec un œil dedans, des gribouillis serrés jusqu''à faire disparaître le pont. Le billet n''a pas encore de valeur, mais il a déjà un style.',
   array['images/actu/2026-10-06-veil-1.jpg', 'images/actu/2026-10-06-veil-2.jpg', 'images/actu/2026-10-06-veil-3.jpg', 'images/actu/2026-10-06-veil-4.jpg', 'images/actu/2026-10-06-veil-5.jpg', 'images/actu/2026-10-06-veil-6.jpg']),
  (date '2026-10-06', 'Deux classes de maternelle à la banque',
   'L''après-midi, deux classes de l''école maternelle Picasso sont venues au Quadrilatère. À cet âge, on ne fait pas de détail : le billet de 5 se colorie en entier, le 10 reçoit des ronds verts, rouges et roses. Personne n''a demandé combien ça valait.',
   array['images/actu/2026-10-06-picasso-1.jpg', 'images/actu/2026-10-06-picasso-2.jpg', 'images/actu/2026-10-06-picasso-3.jpg', 'images/actu/2026-10-06-picasso-4.jpg']),
  (date '2026-10-07', 'Les Lucioles, première séance',
   'Première séance avec Les Lucioles. Autour de la table, des billets de 20, de 50 et de 200 à refaire à sa façon. Sur l''un, un prénom écrit en grand à la place du portrait ; sur un autre, un volcan qui crache sa lave en travers du billet.',
   array['images/actu/2026-10-07-lucioles-1.jpg', 'images/actu/2026-10-07-lucioles-2.jpg', 'images/actu/2026-10-07-lucioles-3.jpg', 'images/actu/2026-10-07-lucioles-4.jpg', 'images/actu/2026-10-07-lucioles-5.jpg']),
  (date '2026-10-07', 'Fin de journée au Quadrilatère',
   'En fin d''après-midi, nouvelle tablée au Quadrilatère. Les planches de 5, 10, 20, 50 et 100 attendent en piles, la tablette lumineuse sert à décalquer, et à la fin certains ont déjà une liasse en main.',
   array['images/actu/2026-10-07-quadri-3.jpg', 'images/actu/2026-10-07-quadri-4.jpg', 'images/actu/2026-10-07-quadri-2.jpg', 'images/actu/2026-10-07-quadri-1.jpg']),
  (date '2026-10-09', 'Les sous de l''EHPAD',
   'Vendredi, la banque s''est installée à l''EHPAD. Feutres, gommettes étoiles et papillons, billets de 20 et de 200 : les résidents ont décoré leurs billets une gommette après l''autre, avec un soin qu''aucune banque centrale n''a jamais eu.',
   array['images/actu/2026-10-09-ehpad-1.jpg', 'images/actu/2026-10-09-ehpad-2.jpg', 'images/actu/2026-10-09-ehpad-3.jpg', 'images/actu/2026-10-09-ehpad-4.jpg', 'images/actu/2026-10-09-ehpad-5.jpg', 'images/actu/2026-10-09-ehpad-6.jpg', 'images/actu/2026-10-09-ehpad-7.jpg']),
  (date '2026-10-12', 'Le GEM passe à la banque',
   'Lundi, le GEM de Beauvais est venu à la banque, au Quadrilatère. Deux de ses membres et Marine, qui les accompagnait, posent avec leurs billets : une planche entière, une liasse déjà découpée, et le sourire de ceux qui viennent de fabriquer leur propre argent.',
   array['images/actu/2026-10-12-gem-1.jpg'])
) as v(date_actu, titre, texte, images)
where not exists (select 1 from actus a where a.titre = v.titre);

-- 8. Actu ajoutée le 2026-10-13 vers 18 h, à la demande de Jiiji (« les ajouts de billets
--    doivent faire partie des actus ») : les 62 planches à imprimer de la page S'enrichir.
--    Couverture en éventail fabriquée à partir des aperçus, puis une planche par valeur.
--    Quand de nouvelles planches arrivent sur le site, une actu les annonce de la même façon.
insert into actus (date_actu, titre, texte, images, publie, auteur)
select date '2026-10-13', '62 planches de billets à imprimer',
  'Les billets dessinés en atelier ont maintenant leurs planches : 62 feuilles A4, du 5 au 500, à télécharger sur le site de la banque. On imprime chez soi, on découpe, et la monnaie circule en vrai papier.

Il y a les rayures arc-en-ciel du 50, la souris du 100, l''ourson à la fleur, les zigzags du 20 : chaque planche reprend un billet tel qu''il a été dessiné, coups de feutre compris.

Toutes les planches sont sur la page « S''enrichir ».',
  array['images/actu/2026-10-13-planches-1.jpg', 'images/actu/2026-10-13-planches-2.jpg', 'images/actu/2026-10-13-planches-3.jpg', 'images/actu/2026-10-13-planches-4.jpg', 'images/actu/2026-10-13-planches-5.jpg', 'images/actu/2026-10-13-planches-6.jpg', 'images/actu/2026-10-13-planches-7.jpg', 'images/actu/2026-10-13-planches-8.jpg'],
  true, null
where not exists (select 1 from actus a where a.titre = '62 planches de billets à imprimer');

-- 9. Actu ajoutée le 2026-10-13 vers 20 h : les billets de l'atelier (chiffres de la session
--    atelier-billets, comptés page par page dans les PDF d'impression A4) et les 772 billets à
--    planches de SCAN-BILLET-2 (une planche A4 par dessin, comme les 62 de SCAN-BILLET-1). Les PDF, aperçus et vignettes vivent dans le dépôt
--    billets-banque-fantome (servi à jeansonpechin.com/billets-banque-fantome/) ; seules les
--    images de l'actu sont livrées avec le site. Jiiji : tous en ligne, sans tri ; les billets
--    sont « prêts à imprimer », pas encore imprimés.
insert into actus (date_actu, titre, texte, images, publie, auteur)
select date '2026-10-13', '837 dessins, 8 381 billets prêts à imprimer',
  'Tous les billets dessinés en atelier sont passés au scanner : 837 dessins originaux, d''enfants et d''adultes, pour une valeur de 45 810 €. Chacun est tiré à dix exemplaires, ce qui fait 8 381 billets prêts à imprimer, pour 459 290 €. Le détail par coupure est dans le tableau.

Les 772 dessins du dernier scan ont aussi chacun leur planche A4 en ligne, remplie de ce seul billet à taille réelle, avec ses traits de coupe. On imprime, on découpe, et la monnaie circule. Avec les 62 premières, cela fait 834 planches sur la page « S''enrichir ».

Parmi elles : des papillons, des extraterrestres en soucoupe, une fusée, un Pac-Man, un ours, une plage à palmiers, et un « We ♥ Beauvais » sur un 500.',
  array['images/actu/2026-10-13-billets-1.jpg', 'images/actu/2026-10-13-billets-tableau.jpg', 'images/actu/2026-10-13-billets-2.jpg', 'images/actu/2026-10-13-billets-3.jpg', 'images/actu/2026-10-13-billets-4.jpg', 'images/actu/2026-10-13-billets-5.jpg', 'images/actu/2026-10-13-billets-6.jpg', 'images/actu/2026-10-13-billets-7.jpg', 'images/actu/2026-10-13-billets-8.jpg'],
  true, null
where not exists (select 1 from actus a where a.titre = '837 dessins, 8 381 billets prêts à imprimer');

-- 10. Dix-sept actus ajoutées le 2026-11-14 vers 12 h 30, publiées, à la demande de Jiiji
--     (« mettre en ligne et dans les actus »). Photos du lot du 12/10 au 13/11, réduites à
--     1600 px, sans EXIF. Chaque photo a été regardée avant : aucun visage reconnaissable,
--     aucun prénom d'enfant, aucun écran ni numéro lisible. Textes courts, sans nom de lieu
--     ni de personne : Jiiji les complète depuis la page Actu.
insert into actus (date_actu, titre, texte, images, publie, auteur)
select v.date_actu, v.titre, v.texte, v.images, true, null
from (values
  (date '2026-10-14', 'Des billets par terre, des gilets orange',
   'Dans une grande salle d''exposition, un groupe d''enfants en gilets orange s''assoit par terre. Ils trient leurs billets dessinés, se les échangent, en laissent un petit tas au pied du mur. Ce jour-là, la banque n''a pas de guichet : elle tient dans les mains.',
   array['images/actu/2026-10-14-gilets-1.jpg', 'images/actu/2026-10-14-gilets-2.jpg']),
  (date '2026-10-16', 'Une mallette dans un rectangle',
   'Une mallette en métal est posée par terre, au milieu d''un rectangle de ruban jaune et noir, à côté d''un distributeur de boissons. Personne n''y touche. C''est un dépôt.',
   array['images/actu/2026-10-16-mallette-1.jpg', 'images/actu/2026-10-16-mallette-2.jpg']),
  (date '2026-10-21', 'On dessine à la banque',
   'Trois personnes dessinent, assises à de longues tables, sous une lampe. Sur une autre table, des billets dessinés et la caisse rouge, ouverte. Au fond, quelqu''un s''est installé devant un vieil ordinateur, sous l''écran de projection.',
   array['images/actu/2026-10-21-tables-1.jpg', 'images/actu/2026-10-21-tables-2.jpg', 'images/actu/2026-10-21-tables-3.jpg', 'images/actu/2026-10-21-tables-4.jpg', 'images/actu/2026-10-21-tables-5.jpg']),
  (date '2026-10-23', 'Les billets sortent de l''imprimerie',
   'Des piles de planches de billets : 10, 20, 50, 100, 200 et 500. Sur le billet de 100, une souris à grandes oreilles et les mots « Cash ton flouze ». Les planches passent ensuite au massicot, et la monnaie devient des liasses.',
   array['images/actu/2026-10-23-imprimerie-1.jpg', 'images/actu/2026-10-23-imprimerie-2.jpg', 'images/actu/2026-10-23-imprimerie-3.jpg', 'images/actu/2026-10-23-imprimerie-4.jpg', 'images/actu/2026-10-23-imprimerie-5.jpg', 'images/actu/2026-10-23-imprimerie-6.jpg', 'images/actu/2026-10-23-imprimerie-7.jpg']),
  (date '2026-10-23', 'Une table pleine de billets',
   'L''après-midi, les billets découpés sont rangés en piles serrées sur une grande table, à côté de la caisse rouge. Autour : les meubles jaunes, un présentoir couvert de billets dessinés, un écran où défile du texte, et l''affiche « Be rich, create your monnaie ».',
   array['images/actu/2026-10-23-table-1.jpg', 'images/actu/2026-10-23-table-2.jpg', 'images/actu/2026-10-23-table-3.jpg', 'images/actu/2026-10-23-table-4.jpg', 'images/actu/2026-10-23-table-5.jpg', 'images/actu/2026-10-23-table-6.jpg', 'images/actu/2026-10-23-table-7.jpg', 'images/actu/2026-10-23-table-8.jpg']),
  (date '2026-10-23', 'Un bureau d''accueil qui imprime des billets',
   'Un bureau d''accueil arrondi, du parquet, des poteaux jaunes, des fenêtres sur des toits de brique. Dessus : un écran, une imprimante, et un petit panneau : « Prochainement, ouverture de votre succursale ». Le 23 octobre, l''imprimante sort une planche de billets de 500.',
   array['images/actu/2026-10-23-accueil-1.jpg', 'images/actu/2026-10-23-accueil-2.jpg', 'images/actu/2026-10-23-accueil-3.jpg', 'images/actu/2026-10-23-accueil-4.jpg']),
  (date '2026-10-25', 'Une forme bleue sur l''écran',
   'Sur l''écran de projection, une forme bleue en dentelle. Autour, la salle sans public : les tables, les écrans, les meubles jaunes. La banque tourne même quand il n''y a personne.',
   array['images/actu/2026-10-25-ecran-1.jpg', 'images/actu/2026-10-25-ecran-2.jpg']),
  (date '2026-10-26', 'BF en lumière',
   'Une guirlande lumineuse fixée au mur dessine deux lettres : B et F. Elle change de couleur : jaune et vert, blanc, orange, bleu. Une enseigne de banque, en plus doux.',
   array['images/actu/2026-10-26-lumiere-1.jpg', 'images/actu/2026-10-26-lumiere-2.jpg', 'images/actu/2026-10-26-lumiere-3.jpg', 'images/actu/2026-10-26-lumiere-4.jpg']),
  (date '2026-10-29', 'Le bureau du banquier',
   'Dans la salle, un bureau avec un écran, un clavier et des pots de feutres. Une veste attend sur le dossier du fauteuil. À gauche, le présentoir de billets dessinés. Le banquier s''est absenté.',
   array['images/actu/2026-10-29-bureau-1.jpg', 'images/actu/2026-10-29-bureau-2.jpg']),
  (date '2026-11-02', 'Le Magot : une table de chéquiers',
   'Une table couverte de chéquiers blancs à bande jaune, empilés. Une main en ouvre un : dedans, un dessin rond, très coloré. Le panneau dit « Le Magot » et « Chéquier Claude Monnaie, 15 € ».',
   array['images/actu/2026-11-02-magot-1.jpg', 'images/actu/2026-11-02-magot-2.jpg', 'images/actu/2026-11-02-magot-3.jpg']),
  (date '2026-11-02', 'Tour de la salle',
   'Un tour complet de la salle, sans public. La table de billets, la caisse rouge « Dépôt d''espèces », un masque doré et un faux lingot, une caisse de tampons en bois. Sur les murs et les poteaux, des panneaux : « Ce que j''ai obtenu », « Les tables lumineuses », « La mallette », « Ouvrez un compte ».',
   array['images/actu/2026-11-02-salle-1.jpg', 'images/actu/2026-11-02-salle-2.jpg', 'images/actu/2026-11-02-salle-3.jpg', 'images/actu/2026-11-02-salle-4.jpg', 'images/actu/2026-11-02-salle-5.jpg']),
  (date '2026-11-04', 'Un pochoir de billet de 5 imprimé en 3D',
   'L''écran de l''imprimante 3D affiche « pochoir-005-euros ». Sur le plateau, le dessin d''un billet de 5 apparaît en fines lignes blanches, couche après couche.',
   array['images/actu/2026-11-04-pochoir-1.jpg', 'images/actu/2026-11-04-pochoir-2.jpg', 'images/actu/2026-11-04-pochoir-3.jpg']),
  (date '2026-11-06', 'La salle en jaune',
   'La salle est éclairée en jaune. Sur une table lumineuse, une rosace dessinée aux feutres, à côté de roues dentées en plastique et d''un dessin encadré.',
   array['images/actu/2026-11-06-jaune-1.jpg', 'images/actu/2026-11-06-jaune-2.jpg', 'images/actu/2026-11-06-jaune-3.jpg', 'images/actu/2026-11-06-jaune-4.jpg']),
  (date '2026-11-07', 'Le billet et son ombre',
   'Une main tient un pochoir noir de billet de 5 devant un mur de pierre. Le soleil passe à travers : l''ombre du billet se pose sur le mur, puis sur le sol. Un billet qui ne pèse rien et qu''on ne peut pas ramasser.',
   array['images/actu/2026-11-07-ombre-1.jpg', 'images/actu/2026-11-07-ombre-2.jpg']),
  (date '2026-11-10', 'Peinture sur billets, chez les petits',
   'Dans une classe de jeunes enfants, des planches de billets de 10, 200 et 500 sont peintes à la gouache. Elles sèchent sur un fil, tenues par des pinces à linge. D''autres sont dessinées au feutre : des fleurs, des cœurs, des bonshommes.',
   array['images/actu/2026-11-10-gouache-1.jpg', 'images/actu/2026-11-10-gouache-2.jpg', 'images/actu/2026-11-10-gouache-3.jpg', 'images/actu/2026-11-10-gouache-4.jpg', 'images/actu/2026-11-10-gouache-5.jpg', 'images/actu/2026-11-10-gouache-6.jpg', 'images/actu/2026-11-10-gouache-7.jpg']),
  (date '2026-11-12', 'Une bibliothèque, un écran, des gradins',
   'Dans une bibliothèque, un écran d''ordinateur éteint attend dans une niche, au bout d''un rayonnage courbe. Plus loin, une petite salle à gradins rouges avec un projecteur. La banque cherche où ouvrir sa prochaine agence.',
   array['images/actu/2026-11-12-gradins-1.jpg', 'images/actu/2026-11-12-gradins-2.jpg']),
  (date '2026-11-13', 'Des billets dessinés par une classe',
   'Dans une classe, les enfants dessinent aux feutres sur des planches de billets de 5, 10, 20, 100 et 500. On y trouve un ours brun, un ballon de basket, des maisons, un arc-en-ciel, des personnages.',
   array['images/actu/2026-11-13-classe-1.jpg', 'images/actu/2026-11-13-classe-2.jpg', 'images/actu/2026-11-13-classe-3.jpg', 'images/actu/2026-11-13-classe-4.jpg', 'images/actu/2026-11-13-classe-5.jpg', 'images/actu/2026-11-13-classe-6.jpg', 'images/actu/2026-11-13-classe-7.jpg', 'images/actu/2026-11-13-classe-8.jpg'])
) as v(date_actu, titre, texte, images)
where not exists (select 1 from actus a where a.titre = v.titre);

-- 11. Actus ajoutées le 2026-11-14 vers 13 h 30, publiées, suite de la section 10 (Jiiji : « Oui, le lot 4 »).
--     Photos de septembre au 9 novembre, réduites à 1600 px, sans EXIF, regardées une par une :
--     aucun visage reconnaissable, aucun prénom d'enfant, aucun écran ni numéro lisible.
insert into actus (date_actu, titre, texte, images, publie, auteur)
select v.date_actu, v.titre, v.texte, v.images, true, null
from (values
  (date '2026-11-09', 'Trousses, feutres et grosses coupures',
   'Sur les tables, des planches de billets de 5, 10, 20, 100, 200 et 500 sont posées entre les trousses et les pots de feutres. Les mains remplissent les cases blanches : des fleurs, un arc-en-ciel, des petits personnages. À la fin, les planches sont empilées au-dessus des bacs à livres. C''est la remise en caisse.',
   array['images/actu/2026-11-09-rayons-1.jpg', 'images/actu/2026-11-09-rayons-2.jpg', 'images/actu/2026-11-09-rayons-3.jpg']),
  (date '2026-11-09', 'Une glace à 500 euros',
   'Sur un billet de 500, quelqu''un a dessiné un cornet de glace à plusieurs boules, avec une étoile au sommet. Sur un billet de 10, une grande forme sombre au crayon. Sur un autre, le nom d''un jeu vidéo. La banque accepte tous les motifs.',
   array['images/actu/2026-11-09-glace-1.jpg', 'images/actu/2026-11-09-glace-2.jpg', 'images/actu/2026-11-09-glace-3.jpg']),
  (date '2026-09-20', 'La banque arrive en caisses',
   'Des caisses rouges, grises et bleues sont alignées contre un mur blanc, pleines de matériel. Quelques jours plus tard, la salle est en place : tables sur tréteaux, tabourets, meubles jaunes, un écran allumé au fond. Devant la vitre, une table porte des piles jaunes et blanches bien alignées. Il n''y a encore personne au guichet.',
   array['images/actu/2026-09-20-caisses-1.jpg', 'images/actu/2026-09-20-caisses-2.jpg', 'images/actu/2026-09-20-caisses-3.jpg']),
  (date '2026-10-04', 'La pochette BF',
   'Une pochette bleue à soufflets, fermée par un élastique, porte deux lettres en ruban jaune : B et F. On la voit posée sur un carrelage, puis sur une table, à côté de planches de billets de 5. Par terre, des billets de 5, 10, 20, 50, 100 et 200, dessinés et découpés, à côté de quelques enveloppes.',
   array['images/actu/2026-10-04-pochette-1.jpg', 'images/actu/2026-10-04-pochette-2.jpg', 'images/actu/2026-10-04-pochette-3.jpg']),
  (date '2026-10-09', 'La mallette sort de la banque',
   'Une mallette en métal est posée dans un couloir vide. On la retrouve sous une halle aux arches rouges, seule au milieu des pavés, sous des fanions de toutes les couleurs. Puis sur le trottoir, à droite de la porte d''une agence Caisse d''Épargne. Elle n''entre pas.',
   array['images/actu/2026-10-09-tournee-1.jpg', 'images/actu/2026-10-09-tournee-2.jpg', 'images/actu/2026-10-09-tournee-3.jpg'])
) as v(date_actu, titre, texte, images)
where not exists (select 1 from actus a where a.titre = v.titre);

-- 12. Photos triées dans les dossiers de projet CLEA du Drive (sous-dossiers PHOTOS), ajoutées à la
--     demande de Jiiji (28/11 : « la mise à jour du site de la banque avec les nouvelles photos »).
--     128 photos choisies par lui sur les planches numérotées, réduites à 1600 px, sans EXIF.
--     Ajoutées aux actus du même jour, plus 4 nouvelles actus titrées du nom du dossier, sans texte.
--     Jiiji : « Oui, hors de la lettre » : les nouvelles actus sont marquées déjà racontées (en_lettre_at),
--     elles ne partent pas dans la lettre de la semaine.
-- Fin de journée au Quadrilatère (2026-10-07) : 6 photos
update actus set images = images || array['images/actu/2026-10-07-quadri-5.jpg', 'images/actu/2026-10-07-quadri-6.jpg', 'images/actu/2026-10-07-quadri-7.jpg', 'images/actu/2026-10-07-quadri-8.jpg', 'images/actu/2026-10-07-quadri-9.jpg', 'images/actu/2026-10-07-quadri-10.jpg']
where id = '37959536-4e71-41f1-9496-f4d442639dac' and not ('images/actu/2026-10-07-quadri-5.jpg' = any(images));
-- La mallette sort de la banque (2026-10-09) : 2 photos
update actus set images = images || array['images/actu/2026-10-09-tournee-4.jpg', 'images/actu/2026-10-09-tournee-5.jpg']
where id = 'a345c327-7408-4e20-bb5a-cfff7a7c5f1c' and not ('images/actu/2026-10-09-tournee-4.jpg' = any(images));
-- Une forme bleue sur l'écran (2026-10-25) : 3 photos
update actus set images = images || array['images/actu/2026-10-25-ecran-3.jpg', 'images/actu/2026-10-25-ecran-4.jpg', 'images/actu/2026-10-25-ecran-5.jpg']
where id = '60529d7f-eec4-44ee-b86f-23a504dd25cb' and not ('images/actu/2026-10-25-ecran-3.jpg' = any(images));
-- Le bureau du banquier (2026-10-29) : 2 photos
update actus set images = images || array['images/actu/2026-10-29-bureau-3.jpg', 'images/actu/2026-10-29-bureau-4.jpg']
where id = 'b00b4253-3883-4a7d-a75f-8df82d95dddf' and not ('images/actu/2026-10-29-bureau-3.jpg' = any(images));
-- Un bureau d'accueil qui imprime des billets (2026-10-23) : 10 photos
update actus set images = images || array['images/actu/2026-10-23-accueil-5.jpg', 'images/actu/2026-10-23-accueil-6.jpg', 'images/actu/2026-10-23-accueil-7.jpg', 'images/actu/2026-10-23-accueil-8.jpg', 'images/actu/2026-10-23-accueil-9.jpg', 'images/actu/2026-10-23-accueil-10.jpg', 'images/actu/2026-10-23-accueil-11.jpg', 'images/actu/2026-10-23-accueil-12.jpg', 'images/actu/2026-10-23-accueil-13.jpg', 'images/actu/2026-10-23-accueil-14.jpg']
where id = '2b030ee6-0728-4b7f-a7c7-77a7bc26881e' and not ('images/actu/2026-10-23-accueil-5.jpg' = any(images));
-- On dessine à la banque (2026-10-21) : 13 photos
update actus set images = images || array['images/actu/2026-10-21-tables-6.jpg', 'images/actu/2026-10-21-tables-7.jpg', 'images/actu/2026-10-21-tables-8.jpg', 'images/actu/2026-10-21-tables-9.jpg', 'images/actu/2026-10-21-tables-10.jpg', 'images/actu/2026-10-21-tables-11.jpg', 'images/actu/2026-10-21-tables-12.jpg', 'images/actu/2026-10-21-tables-13.jpg', 'images/actu/2026-10-21-tables-14.jpg', 'images/actu/2026-10-21-tables-15.jpg', 'images/actu/2026-10-21-tables-16.jpg', 'images/actu/2026-10-21-tables-17.jpg', 'images/actu/2026-10-21-tables-18.jpg']
where id = '32ae432d-cbc4-460f-b692-c6ee27cce4f9' and not ('images/actu/2026-10-21-tables-6.jpg' = any(images));
-- Une table pleine de billets (2026-10-23) : 29 photos
update actus set images = images || array['images/actu/2026-10-23-table-9.jpg', 'images/actu/2026-10-23-table-10.jpg', 'images/actu/2026-10-23-table-11.jpg', 'images/actu/2026-10-23-table-12.jpg', 'images/actu/2026-10-23-table-13.jpg', 'images/actu/2026-10-23-table-14.jpg', 'images/actu/2026-10-23-table-15.jpg', 'images/actu/2026-10-23-table-16.jpg', 'images/actu/2026-10-23-table-17.jpg', 'images/actu/2026-10-23-table-18.jpg', 'images/actu/2026-10-23-table-19.jpg', 'images/actu/2026-10-23-table-20.jpg', 'images/actu/2026-10-23-table-21.jpg', 'images/actu/2026-10-23-table-22.jpg', 'images/actu/2026-10-23-table-23.jpg', 'images/actu/2026-10-23-table-24.jpg', 'images/actu/2026-10-23-table-25.jpg', 'images/actu/2026-10-23-table-26.jpg', 'images/actu/2026-10-23-table-27.jpg', 'images/actu/2026-10-23-table-28.jpg', 'images/actu/2026-10-23-table-29.jpg', 'images/actu/2026-10-23-table-30.jpg', 'images/actu/2026-10-23-table-31.jpg', 'images/actu/2026-10-23-table-32.jpg', 'images/actu/2026-10-23-table-33.jpg', 'images/actu/2026-10-23-table-34.jpg', 'images/actu/2026-10-23-table-35.jpg', 'images/actu/2026-10-23-table-36.jpg', 'images/actu/2026-10-23-table-37.jpg']
where id = '8eb66a84-6133-4093-a0d1-137ec445a667' and not ('images/actu/2026-10-23-table-9.jpg' = any(images));
-- Un pochoir de billet de 5 imprimé en 3D (2026-11-04) : 3 photos
update actus set images = images || array['images/actu/2026-11-04-pochoir-4.jpg', 'images/actu/2026-11-04-pochoir-5.jpg', 'images/actu/2026-11-04-pochoir-6.jpg']
where id = 'e4f289c6-a61a-40c6-9489-8f95f6bd90b8' and not ('images/actu/2026-11-04-pochoir-4.jpg' = any(images));
-- Le billet et son ombre (2026-11-07) : 12 photos
update actus set images = images || array['images/actu/2026-11-07-ombre-3.jpg', 'images/actu/2026-11-07-ombre-4.jpg', 'images/actu/2026-11-07-ombre-5.jpg', 'images/actu/2026-11-07-ombre-6.jpg', 'images/actu/2026-11-07-ombre-7.jpg', 'images/actu/2026-11-07-ombre-8.jpg', 'images/actu/2026-11-07-ombre-9.jpg', 'images/actu/2026-11-07-ombre-10.jpg', 'images/actu/2026-11-07-ombre-11.jpg', 'images/actu/2026-11-07-ombre-12.jpg', 'images/actu/2026-11-07-ombre-13.jpg', 'images/actu/2026-11-07-ombre-14.jpg']
where id = 'e5d497da-2929-4c40-b094-8faf2f3f8a0a' and not ('images/actu/2026-11-07-ombre-3.jpg' = any(images));
-- Tour de la salle (2026-11-02) : 35 photos
update actus set images = images || array['images/actu/2026-11-02-salle-6.jpg', 'images/actu/2026-11-02-salle-7.jpg', 'images/actu/2026-11-02-salle-8.jpg', 'images/actu/2026-11-02-salle-9.jpg', 'images/actu/2026-11-02-salle-10.jpg', 'images/actu/2026-11-02-salle-11.jpg', 'images/actu/2026-11-02-salle-12.jpg', 'images/actu/2026-11-02-salle-13.jpg', 'images/actu/2026-11-02-salle-14.jpg', 'images/actu/2026-11-02-salle-15.jpg', 'images/actu/2026-11-02-salle-16.jpg', 'images/actu/2026-11-02-salle-17.jpg', 'images/actu/2026-11-02-salle-18.jpg', 'images/actu/2026-11-02-salle-19.jpg', 'images/actu/2026-11-02-salle-20.jpg', 'images/actu/2026-11-02-salle-21.jpg', 'images/actu/2026-11-02-salle-22.jpg', 'images/actu/2026-11-02-salle-23.jpg', 'images/actu/2026-11-02-salle-24.jpg', 'images/actu/2026-11-02-salle-25.jpg', 'images/actu/2026-11-02-salle-26.jpg', 'images/actu/2026-11-02-salle-27.jpg', 'images/actu/2026-11-02-salle-28.jpg', 'images/actu/2026-11-02-salle-29.jpg', 'images/actu/2026-11-02-salle-30.jpg', 'images/actu/2026-11-02-salle-31.jpg', 'images/actu/2026-11-02-salle-32.jpg', 'images/actu/2026-11-02-salle-33.jpg', 'images/actu/2026-11-02-salle-34.jpg', 'images/actu/2026-11-02-salle-35.jpg', 'images/actu/2026-11-02-salle-36.jpg', 'images/actu/2026-11-02-salle-37.jpg', 'images/actu/2026-11-02-salle-38.jpg', 'images/actu/2026-11-02-salle-39.jpg', 'images/actu/2026-11-02-salle-40.jpg']
where id = 'b41d7e71-27ee-4ad2-b9f1-2a2b19b6b496' and not ('images/actu/2026-11-02-salle-6.jpg' = any(images));
-- La salle en jaune (2026-11-06) : 1 photos
update actus set images = images || array['images/actu/2026-11-06-jaune-5.jpg']
where id = '1fa594b5-9787-4e00-8c81-3d7e0e4e0e4b' and not ('images/actu/2026-11-06-jaune-5.jpg' = any(images));
insert into actus (date_actu, titre, texte, images, publie, auteur, en_lettre_at)
select date '2026-09-22', 'La classe, école Picasso', null, array['images/actu/2026-09-22-picasso-classe-1.jpg', 'images/actu/2026-09-22-picasso-classe-2.jpg', 'images/actu/2026-09-22-picasso-classe-3.jpg', 'images/actu/2026-09-22-picasso-classe-4.jpg'], true, null, now()
where not exists (select 1 from actus a where a.titre = 'La classe, école Picasso');
insert into actus (date_actu, titre, texte, images, publie, auteur, en_lettre_at)
select date '2026-09-27', 'La banque installée (Photaumnales)', null, array['images/actu/2026-09-27-photaumnales-1.jpg', 'images/actu/2026-09-27-photaumnales-2.jpg'], true, null, now()
where not exists (select 1 from actus a where a.titre = 'La banque installée (Photaumnales)');
insert into actus (date_actu, titre, texte, images, publie, auteur, en_lettre_at)
select date '2026-09-28', 'Rendez-vous aux Lucioles', null, array['images/actu/2026-09-28-lucioles-rdv-1.jpg', 'images/actu/2026-09-28-lucioles-rdv-2.jpg'], true, null, now()
where not exists (select 1 from actus a where a.titre = 'Rendez-vous aux Lucioles');
insert into actus (date_actu, titre, texte, images, publie, auteur, en_lettre_at)
select date '2026-10-01', 'La banque, autres vues', null, array['images/actu/2026-10-01-vues-1.jpg', 'images/actu/2026-10-01-vues-2.jpg', 'images/actu/2026-10-01-vues-3.jpg', 'images/actu/2026-10-01-vues-4.jpg'], true, null, now()
where not exists (select 1 from actus a where a.titre = 'La banque, autres vues');

-- 13. Actu en tête du fil, ajoutée le 2026-11-28 à la demande de Jiiji (« Oui, en haut ») : il ne voyait pas
--     la mise à jour, le haut du fil n'avait pas changé. Elle reprend les 128 photos de la section 12, qui restent
--     aussi dans les actus de leur jour. Les 5 premières montrent des gens qui dessinent ou visitent et la table
--     de billets. Hors de la lettre de la semaine (en_lettre_at rempli), comme les 4 de la section 12.
insert into actus (date_actu, titre, texte, images, publie, auteur, en_lettre_at)
select date '2026-11-28', 'Nouvelles photos de la banque',
  '128 photos, de septembre à novembre, ajoutées au fil le 28 novembre. Chacune est aussi rangée plus bas, dans la nouvelle de son jour.',
  array['images/actu/2026-10-21-tables-7.jpg', 'images/actu/2026-10-07-quadri-9.jpg', 'images/actu/2026-10-23-table-21.jpg', 'images/actu/2026-10-21-tables-15.jpg', 'images/actu/2026-10-21-tables-11.jpg', 'images/actu/2026-09-22-picasso-classe-1.jpg', 'images/actu/2026-09-22-picasso-classe-2.jpg', 'images/actu/2026-09-22-picasso-classe-3.jpg', 'images/actu/2026-09-22-picasso-classe-4.jpg', 'images/actu/2026-09-27-photaumnales-1.jpg', 'images/actu/2026-09-27-photaumnales-2.jpg', 'images/actu/2026-09-28-lucioles-rdv-1.jpg', 'images/actu/2026-09-28-lucioles-rdv-2.jpg', 'images/actu/2026-10-07-quadri-5.jpg', 'images/actu/2026-10-07-quadri-6.jpg', 'images/actu/2026-10-07-quadri-7.jpg', 'images/actu/2026-10-07-quadri-8.jpg', 'images/actu/2026-10-07-quadri-10.jpg', 'images/actu/2026-10-09-tournee-4.jpg', 'images/actu/2026-10-09-tournee-5.jpg', 'images/actu/2026-10-01-vues-1.jpg', 'images/actu/2026-10-01-vues-2.jpg', 'images/actu/2026-10-01-vues-3.jpg', 'images/actu/2026-10-01-vues-4.jpg', 'images/actu/2026-10-25-ecran-3.jpg', 'images/actu/2026-10-25-ecran-4.jpg', 'images/actu/2026-10-25-ecran-5.jpg', 'images/actu/2026-10-29-bureau-3.jpg', 'images/actu/2026-10-29-bureau-4.jpg', 'images/actu/2026-10-23-accueil-5.jpg', 'images/actu/2026-10-23-accueil-6.jpg', 'images/actu/2026-10-23-accueil-7.jpg', 'images/actu/2026-10-23-accueil-8.jpg', 'images/actu/2026-10-23-accueil-9.jpg', 'images/actu/2026-10-23-accueil-10.jpg', 'images/actu/2026-10-23-accueil-11.jpg', 'images/actu/2026-10-23-accueil-12.jpg', 'images/actu/2026-10-23-accueil-13.jpg', 'images/actu/2026-10-23-accueil-14.jpg', 'images/actu/2026-10-21-tables-6.jpg', 'images/actu/2026-10-21-tables-8.jpg', 'images/actu/2026-10-21-tables-9.jpg', 'images/actu/2026-10-21-tables-10.jpg', 'images/actu/2026-10-21-tables-12.jpg', 'images/actu/2026-10-21-tables-13.jpg', 'images/actu/2026-10-21-tables-14.jpg', 'images/actu/2026-10-21-tables-16.jpg', 'images/actu/2026-10-21-tables-17.jpg', 'images/actu/2026-10-21-tables-18.jpg', 'images/actu/2026-10-23-table-9.jpg', 'images/actu/2026-10-23-table-10.jpg', 'images/actu/2026-10-23-table-11.jpg', 'images/actu/2026-10-23-table-12.jpg', 'images/actu/2026-10-23-table-13.jpg', 'images/actu/2026-10-23-table-14.jpg', 'images/actu/2026-10-23-table-15.jpg', 'images/actu/2026-10-23-table-16.jpg', 'images/actu/2026-10-23-table-17.jpg', 'images/actu/2026-10-23-table-18.jpg', 'images/actu/2026-10-23-table-19.jpg', 'images/actu/2026-10-23-table-20.jpg', 'images/actu/2026-10-23-table-22.jpg', 'images/actu/2026-10-23-table-23.jpg', 'images/actu/2026-10-23-table-24.jpg', 'images/actu/2026-10-23-table-25.jpg', 'images/actu/2026-10-23-table-26.jpg', 'images/actu/2026-10-23-table-27.jpg', 'images/actu/2026-10-23-table-28.jpg', 'images/actu/2026-10-23-table-29.jpg', 'images/actu/2026-10-23-table-30.jpg', 'images/actu/2026-10-23-table-31.jpg', 'images/actu/2026-10-23-table-32.jpg', 'images/actu/2026-10-23-table-33.jpg', 'images/actu/2026-10-23-table-34.jpg', 'images/actu/2026-10-23-table-35.jpg', 'images/actu/2026-10-23-table-36.jpg', 'images/actu/2026-10-23-table-37.jpg', 'images/actu/2026-11-04-pochoir-4.jpg', 'images/actu/2026-11-04-pochoir-5.jpg', 'images/actu/2026-11-04-pochoir-6.jpg', 'images/actu/2026-11-07-ombre-3.jpg', 'images/actu/2026-11-07-ombre-4.jpg', 'images/actu/2026-11-07-ombre-5.jpg', 'images/actu/2026-11-07-ombre-6.jpg', 'images/actu/2026-11-07-ombre-7.jpg', 'images/actu/2026-11-07-ombre-8.jpg', 'images/actu/2026-11-07-ombre-9.jpg', 'images/actu/2026-11-07-ombre-10.jpg', 'images/actu/2026-11-07-ombre-11.jpg', 'images/actu/2026-11-07-ombre-12.jpg', 'images/actu/2026-11-07-ombre-13.jpg', 'images/actu/2026-11-07-ombre-14.jpg', 'images/actu/2026-11-02-salle-6.jpg', 'images/actu/2026-11-02-salle-7.jpg', 'images/actu/2026-11-02-salle-8.jpg', 'images/actu/2026-11-02-salle-9.jpg', 'images/actu/2026-11-02-salle-10.jpg', 'images/actu/2026-11-02-salle-11.jpg', 'images/actu/2026-11-02-salle-12.jpg', 'images/actu/2026-11-02-salle-13.jpg', 'images/actu/2026-11-02-salle-14.jpg', 'images/actu/2026-11-02-salle-15.jpg', 'images/actu/2026-11-02-salle-16.jpg', 'images/actu/2026-11-02-salle-17.jpg', 'images/actu/2026-11-02-salle-18.jpg', 'images/actu/2026-11-02-salle-19.jpg', 'images/actu/2026-11-02-salle-20.jpg', 'images/actu/2026-11-02-salle-21.jpg', 'images/actu/2026-11-02-salle-22.jpg', 'images/actu/2026-11-02-salle-23.jpg', 'images/actu/2026-11-02-salle-24.jpg', 'images/actu/2026-11-02-salle-25.jpg', 'images/actu/2026-11-02-salle-26.jpg', 'images/actu/2026-11-02-salle-27.jpg', 'images/actu/2026-11-02-salle-28.jpg', 'images/actu/2026-11-02-salle-29.jpg', 'images/actu/2026-11-02-salle-30.jpg', 'images/actu/2026-11-02-salle-31.jpg', 'images/actu/2026-11-02-salle-32.jpg', 'images/actu/2026-11-02-salle-33.jpg', 'images/actu/2026-11-02-salle-34.jpg', 'images/actu/2026-11-02-salle-35.jpg', 'images/actu/2026-11-02-salle-36.jpg', 'images/actu/2026-11-02-salle-37.jpg', 'images/actu/2026-11-02-salle-38.jpg', 'images/actu/2026-11-02-salle-39.jpg', 'images/actu/2026-11-02-salle-40.jpg', 'images/actu/2026-11-06-jaune-5.jpg'], true, null, now()
where not exists (select 1 from actus a where a.titre = 'Nouvelles photos de la banque');

-- 14. Actus du 27/11 avec les photos les plus récentes du Drive (dossiers de projet CLEA, sous-dossiers PHOTOS),
--     à la place de l'actu du 28/11 aux 128 photos, que Jiiji n'aimait pas (« racontent rien », 01/12).
--     Jiiji, 02/12 : « Oui, et dans la lettre ». L'actu du 28/11 est cachée (publie = false), pas supprimée.
--     Les deux nouvelles actus partent dans la lettre de la semaine (en_lettre_at vide).
update actus set publie = false where id = '22b64508-2639-4f09-973a-450064c00721';
insert into actus (date_actu, titre, texte, images, publie, auteur, created_at)
select date '2026-11-27', 'Votre solde est une opinion',
  'Dans une vitrine, au bord d''une rue, vingt et une affiches de la banque sur trois rangées. Des fantômes blancs attendent dans des pièces blanches et jaunes. Sur chaque affiche, une phrase : « Votre argent vous attend. », « Ici, personne ne vous juge. », « Le coffre est vide. », « Vos économies dorment. » Et, plusieurs fois : « Votre solde est une opinion. »',
  array['images/actu/2026-11-27-vitrine-1.jpg'], true, null, now()
where not exists (select 1 from actus a where a.titre = 'Votre solde est une opinion');
insert into actus (date_actu, titre, texte, images, publie, auteur, created_at)
select date '2026-11-27', 'Des billets de 100 à la médiathèque',
  'Vendredi, séance de dessin à la médiathèque du centre-ville, à côté du bureau de la banque. Sur des planches de billets de 100, on dessine un visage, une rose rouge en spirale, un sapin et son étoile. Sur une autre planche, de grandes lignes noires et rouges traversent les billets.

Sur la table : des pochoirs de billets de 50 et de 500, des pots de crayons, et des liasses de billets déjà dessinés, tenues par un élastique.',
  array['images/actu/2026-11-27-mediatheque-1.jpg', 'images/actu/2026-11-27-mediatheque-2.jpg', 'images/actu/2026-11-27-mediatheque-3.jpg', 'images/actu/2026-11-27-mediatheque-4.jpg'], true, null, now() + interval '1 second'
where not exists (select 1 from actus a where a.titre = 'Des billets de 100 à la médiathèque');

-- 15. Actus du 01/12 (premier soir à la médiathèque Argentine) et du 04/12 (Jean Macé, grands chèques à la craie),
--     photos de l'arrivage du 05/12, rangées sur le Drive CLEA. Jiiji, 05/12 : « Oui, publie », et des pièces
--     plutôt que des fleurs pour cacher les visages dans les publications en ligne. Elles partent dans la lettre
--     de la semaine (en_lettre_at vide).
insert into actus (date_actu, titre, texte, images, publie, auteur, created_at)
select date '2026-12-01', 'Premier soir à la médiathèque Argentine',
  'Mardi, premier des quatre soirs de la banque à la médiathèque Argentine. La mallette est ouverte sur la table, pleine de liasses de billets dessinés, à côté d''une boîte de feutres de toutes les couleurs. Trois jeunes remplissent des planches de billets de 100 et de 50. Dehors, la nuit tombe.',
  array['images/actu/2026-12-01-argentine-1.jpg', 'images/actu/2026-12-01-argentine-2.jpg', 'images/actu/2026-12-01-argentine-3.jpg'], true, null, now()
where not exists (select 1 from actus a where a.titre = 'Premier soir à la médiathèque Argentine');
insert into actus (date_actu, titre, texte, images, publie, auteur, created_at)
select date '2026-12-04', 'De grands chèques sur les ardoises',
  'Vendredi, deuxième séance avec une classe de l''école Jean Macé. Dans la cour, sur les grandes ardoises fixées au mur de briques, un chèque est tracé à la craie : BF en haut à gauche, une ligne pour le montant, une pour le nom. Posé sur le cadre de chaque ardoise, un petit chèque dessiné : un œil bleu sur l''un, un cheval bleu sur l''autre. En dessous, les élèves les recopient en très grand, jusqu''à recouvrir tout le chèque. Sur un cadre, à la craie : « PAS CHER ».',
  array['images/actu/2026-12-04-jean-mace-1.jpg', 'images/actu/2026-12-04-jean-mace-2.jpg', 'images/actu/2026-12-04-jean-mace-3.jpg', 'images/actu/2026-12-04-jean-mace-4.jpg'], true, null, now() + interval '1 second'
where not exists (select 1 from actus a where a.titre = 'De grands chèques sur les ardoises');
