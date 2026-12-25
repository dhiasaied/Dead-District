import '../sim/district.dart';
import '../sim/game_sim.dart' show Goal, InteractionKind;
import '../sim/zombie.dart' show ZombieKind;
import '../sim/stealth.dart';

/// Interface texts: English, with French as an option.
class Strings {
  const Strings(this._fr);
  final bool _fr;
  String _(String fr, String en) => _fr ? fr : en;

  String get loading => _('Entrée dans le district', 'Entering the district');
  String get loadError => _("Le moteur 3D n'a pas pu démarrer sur cet appareil.", 'The 3D engine could not start on this device.');
  String get tapToStart => _('Toucher pour commencer', 'Tap to begin');
  String get tagline => _('Six quartiers à traverser avant le dernier bateau.', 'Six districts to cross before the last boat.');

  String get whoPlays => _('Qui joue ?', 'Who is playing?');
  String get whoPlaysHint => _('Ce choix règle la violence à l’écran. Il se modifie dans les réglages, sous Contrôle parental.', 'This sets how violence is shown. Change it later in Settings, under Parental control.');
  String get young => _('10 à 15 ans', 'Ages 10 to 15');
  String get gentleHint => _('Pas de flash rouge, les infectés disparaissent aussitôt.', 'No red flashes, infected vanish at once.');
  String get youngHint => _('Mode adouci : pas de flash rouge, les infectés disparaissent aussitôt.', 'Gentle mode: no red flashes, infected vanish at once.');
  String get older => _('16 ans et plus', 'Ages 16 and up');
  String get olderHint => _('Mode standard : blessures visibles à l’écran, sans sang.', 'Standard mode: the screen reacts to wounds, no blood.');

  String get play => _('Jouer', 'Play');
  String get resume => _('Reprendre', 'Resume');
  String get settings => _('Réglages', 'Settings');
  String get howTo => _('Commandes', 'Controls');
  String get quit => _('Quitter la partie', 'Leave the game');
  String get back => _('Retour', 'Back');
  String get paused => _('Pause', 'Paused');

  String get objective => _('Objectif', 'Objective');
  // --- campaign
  String levelName(LevelId id) => switch (id) {
        LevelId.quarter => _('Quartier 07', 'District 07'),
        LevelId.hospital => _('Hôpital Nord', 'North Hospital'),
        LevelId.metro => _('Métro, ligne 3', 'Metro, Line 3'),
        LevelId.market => _('Marché couvert', 'Covered Market'),
        LevelId.plant => _('Usine chimique', 'Chemical Plant'),
        LevelId.harbour => _('Port de commerce', 'Harbour'),
      };
  String levelNumber(LevelId id) => _('Niveau ${id.index + 1}', 'Level ${id.index + 1}');
  String story(LevelId id) => switch (id) {
        LevelId.quarter => _('L’air du quartier devient irrespirable. Trois purificateurs sont encore réparables, et l’abri n’ouvrira pas sans eux.', 'The air is turning bad. Three purifiers can still be repaired, and the shelter will not open without them.'),
        LevelId.hospital => _('L’abri manque de médicaments. Une ambulance attend derrière l’hôpital, mais ses portes sont électriques et le courant est coupé.', 'The shelter needs medicine. An ambulance waits behind the hospital, but its doors are electric and the power is out.'),
        LevelId.metro => _('Les rues sont bloquées. Il reste la ligne 3, inondée et plongée dans le noir. L’eau ralentit la marche et porte le bruit.', 'The streets are blocked. Line 3 is left, flooded and pitch dark. Water slows you down and carries every sound.'),
        LevelId.market => _('Trois personnes se cachent dans le marché. Un camion peut les évacuer, à condition de les y conduire.', 'Three people are hiding in the market. A truck can take them away, if someone leads them to it.'),
        LevelId.plant => _('Quatre vannes fuient et le vent pousse le gaz vers la ville. Plus elles restent ouvertes, plus l’air tue vite.', 'Four valves are leaking and the wind blows the gas towards the city. The longer they stay open, the deadlier the air.'),
        LevelId.harbour => _('Un dernier bateau peut venir si quelqu’un allume le signal du quai. La lumière l’appellera, lui et tous les infectés du port.', 'One last boat will come if someone lights the signal on the quay. The light will call it, and every infected in the harbour.'),
      };
  String mission(LevelId id) => switch (id) {
        LevelId.quarter => _('Rallumer 3 purificateurs, puis rejoindre l’abri.', 'Restart 3 purifiers, then reach the shelter.'),
        LevelId.hospital => _('Trouver 3 fusibles, relancer le générateur, sortir par les urgences.', 'Find 3 fuses, restart the generator, leave through Emergency.'),
        LevelId.metro => _('Lever 2 grilles et atteindre l’escalier d’Arsenal.', 'Raise 2 gates and reach the Arsenal stairs.'),
        LevelId.market => _('Trouver 3 survivants et les conduire au camion.', 'Find 3 survivors and lead them to the truck.'),
        LevelId.plant => _('Fermer 4 vannes avant que l’air soit mortel, puis sortir.', 'Close 4 valves before the air turns deadly, then get out.'),
        LevelId.harbour => _('Allumer le signal, tenir 2 minutes, monter à bord.', 'Light the signal, hold for 2 minutes, get on board.'),
      };

  /// What is new and dangerous in a level.
  String warning(LevelId id) => switch (id) {
        LevelId.quarter => _('Les tirs et les machines attirent les infectés.', 'Shots and machines draw the infected.'),
        LevelId.hospital => _('Nouveau : le Coureur. Très rapide, tombe en deux balles.', 'New: the Runner. Very fast, falls in two bullets.'),
        LevelId.metro => _('La lampe s’épuise : ramassez les piles.', 'The flashlight runs down: pick up batteries.'),
        LevelId.market => _('Nouveau : le Colosse. Lent, très résistant, visez la tête.', 'New: the Brute. Slow, very tough, aim for the head.'),
        LevelId.plant => _('L’air devient mortel : ne vous attardez pas.', 'The air turns deadly: do not linger.'),
        LevelId.harbour => _('Les vagues sont de plus en plus fortes. Gardez des munitions.', 'The waves keep growing. Save your ammunition.'),
      };

  /// Infected met for the first time in a level, besides the main warning.
  List<ZombieKind> newKinds(LevelId id) => switch (id) { LevelId.metro => const [ZombieKind.blind, ZombieKind.stalker], LevelId.market => const [ZombieKind.screamer], _ => const [] };
  String kindHint(ZombieKind k) => switch (k) {
        ZombieKind.screamer => _('Nouveau : la Hurleuse. Son cri appelle la horde : arrêtez-la d’abord.', 'New: the Screamer. Its cry calls the horde: stop it first.'),
        ZombieKind.blind => _('Nouveau : l’Aveugle. Ne voit rien, entend tout : passez accroupi.', 'New: the Blind One. Sees nothing, hears everything: crouch past it.'),
        ZombieKind.stalker => _('Nouveau : le Rôdeur. Il fuit la lumière : gardez la lampe sur lui.', 'New: the Stalker. It flees from light: keep the flashlight on it.'),
        _ => '',
      };
  String get echoHint => _('Echo vous accompagne. Ce chien grogne au danger et déterre les réserves cachées.', 'Echo comes with you. The dog growls at danger and digs up hidden supplies.');

  String get cityMap => _('Carte de la ville', 'City map');
  String get start => _('Commencer', 'Start');
  String get locked => _('Verrouillé', 'Locked');
  String lockedHint(LevelId id) => _('Terminez d’abord : ${levelName(LevelId.values[id.index - 1])}', 'Finish first: ${levelName(LevelId.values[id.index - 1])}');
  String get nextLevel => _('Niveau suivant', 'Next level');
  String get replay => _('Rejouer', 'Play again');
  String get mainMenu => _('Menu', 'Menu');
  String get map => _('Carte', 'Map');
  String get missionDone => _('Mission accomplie', 'Mission complete');
  String get missionFailed => _('Mission échouée', 'Mission failed');
  String get campaignDone => _('Vous avez quitté la ville. Merci d’avoir joué.', 'You made it out of the city. Thank you for playing.');
  String get starSuccess => _('Mission réussie', 'Mission completed');
  String starTime(String t) => _('En moins de $t', 'Under $t');
  String starAccuracy(int p) => _('Précision d’au moins $p\u00a0%', 'Accuracy of at least $p%');
  String get best => _('Record', 'Best');
  String starsOf(int n) => _('$n sur 3 étoiles', '$n of 3 stars');
  String get newDanger => _('Danger', 'Danger');
  String percent(int n) => _('$n\u00a0%', '$n%');
  String get resetCampaign => _('Progression de la campagne', 'Campaign progress');
  String get resetCampaignHint => _('Efface les niveaux débloqués et les étoiles.', 'Erases unlocked levels and stars.');
  String get erase => _('Effacer', 'Erase');
  String get confirmErase => _('Effacer toute la progression ?', 'Erase all progress?');
  String get cancel => _('Annuler', 'Cancel');

  String goalText(({Goal goal, int done, int total}) g) => switch (g.goal) {
        Goal.purifiers => _('Rallumer les purificateurs  ${g.done}/${g.total}', 'Restart the purifiers  ${g.done}/${g.total}'),
        Goal.shelter => _('Rejoindre l’abri 07', 'Reach Shelter 07'),
        Goal.fuses => _('Trouver les fusibles  ${g.done}/${g.total}', 'Find the fuses  ${g.done}/${g.total}'),
        Goal.generator => _('Relancer le générateur', 'Restart the generator'),
        Goal.ambulance => _('Sortir par les urgences', 'Leave through Emergency'),
        Goal.winches => _('Lever les grilles  ${g.done}/${g.total}', 'Raise the gates  ${g.done}/${g.total}'),
        Goal.stairs => _('Atteindre la sortie Arsenal', 'Reach the Arsenal exit'),
        Goal.find => _('Trouver les survivants  ${g.done}/${g.total}', 'Find the survivors  ${g.done}/${g.total}'),
        Goal.escort => _('Conduire les survivants au camion  ${g.done}/${g.total}', 'Lead the survivors to the truck  ${g.done}/${g.total}'),
        Goal.truck => _('Monter dans le camion', 'Get on the truck'),
        Goal.valves => _('Fermer les vannes  ${g.done}/${g.total}', 'Close the valves  ${g.done}/${g.total}'),
        Goal.plantGate => _('Sortir par la porte nord', 'Leave through the north gate'),
        Goal.beacon => _('Allumer le signal du quai', 'Light the signal on the quay'),
        Goal.hold => _('Tenir jusqu’au bateau', 'Hold until the boat arrives'),
        Goal.boat => _('Monter à bord', 'Get on board'),
      };
  String goalCount(({Goal goal, int done, int total}) g) => g.total == 0 ? '' : '${g.done}/${g.total}';
  String pair(String name, String value) => _('$name\u00a0: $value', '$name: $value');
  String get noShot => _('Aucun tir', 'No shot');
  String prompt(LevelId id, InteractionKind kind, DeviceKind? device, [HidingKind? place]) => switch (kind) {
        InteractionKind.hide => switch (place) {
            HidingKind.car => _('Se cacher dans le véhicule', 'Hide in the vehicle'),
            HidingKind.container => _('Se cacher dans le conteneur', 'Hide in the container'),
            HidingKind.stall => _('Se cacher sous l’étal', 'Hide under the stall'),
            _ => _('Se cacher dans le casier', 'Hide in the locker'),
          },
        InteractionKind.leave => _('Sortir de la cachette', 'Leave the hiding place'),
        InteractionKind.talk => _('Maintenir pour rassurer', 'Hold to reassure'),
        InteractionKind.help => _('Maintenir pour relever', 'Hold to help up'),
        InteractionKind.exit => switch (id) {
            LevelId.quarter => _('Entrer dans l’abri', 'Enter the shelter'),
            LevelId.hospital => _('Rejoindre l’ambulance', 'Get to the ambulance'),
            LevelId.metro => _('Monter l’escalier', 'Climb the stairs'),
            LevelId.market => _('Monter dans le camion', 'Get on the truck'),
            LevelId.plant => _('Franchir la porte', 'Go through the gate'),
            LevelId.harbour => _('Monter à bord', 'Get on board'),
          },
        InteractionKind.device => switch (device) {
            DeviceKind.fuse => _('Maintenir pour prendre le fusible', 'Hold to take the fuse'),
            DeviceKind.generator => _('Maintenir pour relancer', 'Hold to restart'),
            DeviceKind.winch => _('Maintenir pour lever la grille', 'Hold to raise the gate'),
            DeviceKind.valve => _('Maintenir pour fermer la vanne', 'Hold to close the valve'),
            DeviceKind.beacon => _('Maintenir pour allumer', 'Hold to light'),
            _ => _('Maintenir pour rallumer', 'Hold to restart'),
          },
      };
  String get crouch => _('S’accroupir', 'Crouch');
  String get dodge => _('Esquiver', 'Dodge');
  String get throwItem => _('Lancer', 'Throw');
  String get throwHelp => _('Lancer (glisser ou T : changer)', 'Throw (slide or T: change)');
  String get bark => _('Faire aboyer Echo', 'Make Echo bark');
  String itemName(ThrowKind k) => switch (k) { ThrowKind.bottle => _('Bouteille', 'Bottle'), ThrowKind.radio => _('Radio', 'Radio'), ThrowKind.flare => _('Fusée éclairante', 'Flare') };
  String gotItem(ThrowKind k) => '+1 ${itemName(k).toLowerCase()}';
  String get perfectDodge => _('Esquive parfaite', 'Perfect dodge');
  String get hidden => _('Caché', 'Hidden');
  String get seen => _('Repéré', 'Seen');
  String get draggedOut => _('Ils vous ont trouvé', 'They found you');
  String get echoTired => _('Echo reprend son souffle', 'Echo is catching his breath');
  String get echoFound => _('Echo a trouvé une réserve', 'Echo found a supply');
  String get screamHeard => _('Un cri appelle la horde', 'A scream calls the horde');

  /// [angle] is seen from the player: 0 ahead, positive to the left.
  String echoGrowl(double angle) => angle.abs() < .8
      ? _('Echo grogne : devant vous', 'Echo growls: ahead')
      : (angle.abs() > 2.35 ? _('Echo grogne : derrière vous', 'Echo growls: behind you') : (angle > 0 ? _('Echo grogne : à gauche', 'Echo growls: left') : _('Echo grogne : à droite', 'Echo growls: right')));
  String get stealthTip => _('Accroupi, vos pas sont silencieux et on vous voit de moins loin. Le tonnerre couvre les tirs. Se cacher trop souvent apprend à la horde où chercher.', 'Crouched, your steps are silent and you are seen from less far. Thunder covers gunshots. Hiding too often teaches the horde where to look.');
  String get fuseTaken => _('Fusible récupéré', 'Fuse taken');
  String get powerBack => _('Le courant revient', 'The power is back');
  String get grilleUp => _('La grille se lève', 'The gate is rising');
  String get valveShut => _('Vanne fermée', 'Valve closed');
  String get beaconLit => _('Signal allumé : ils arrivent', 'Signal lit: they are coming');
  String get boatSeen => _('Le bateau est en vue', 'The boat is in sight');
  String get foundOne => _('Le survivant vous suit', 'The survivor is following you');
  String get savedOne => _('Un survivant est à l’abri', 'One survivor is safe');
  String get civilianHurt => _('Un survivant est blessé, relevez-le', 'A survivor is hurt, help them up');
  String get batteryUp => _('Pile neuve', 'Fresh battery');
  String get batteryLow => _('La lampe faiblit', 'The flashlight is fading');
  String exitReady(LevelId id) => switch (id) {
        LevelId.quarter => _('L’abri est ouvert', 'The shelter is open'),
        LevelId.hospital => _('Les urgences sont ouvertes', 'Emergency is open'),
        LevelId.metro => _('La sortie est ouverte', 'The exit is open'),
        LevelId.market => _('Tout le monde est là', 'Everyone is here'),
        LevelId.plant => _('La porte nord est ouverte', 'The north gate is open'),
        LevelId.harbour => _('Le bateau est à quai', 'The boat has docked'),
      };
  String get battery => _('Pile de la lampe', 'Flashlight battery');
  String get health => _('Santé', 'Health');
  String get stamina => _('Endurance', 'Stamina');
  String get ammo => _('Munitions', 'Ammunition');
  String get toxicAir => _('Air toxique', 'Toxic air');
  String get contamination => _('Contamination', 'Contamination');
  String get purifierOnline => _('Purificateur en marche', 'Purifier online');
  String get noiseWarning => _('Le bruit attire les infectés', 'The noise draws the infected');
  String gotAmmo(int n) => _('+$n munitions', '+$n rounds');
  String get gotMedkit => _('+1 trousse de soins', '+1 first aid kit');
  String get reloading => _('Rechargement', 'Reloading');
  String get emptyGun => _('Plus de munitions', 'Out of ammo');

  String get time => _('Temps', 'Time');
  String get infectedDown => _('Infectés neutralisés', 'Infected stopped');
  String get restart => _('Recommencer', 'Restart');
  String get accuracy => _('Précision', 'Accuracy');

  String get graphics => _('Graphismes', 'Graphics');
  String get controls => _('Commandes', 'Controls');
  String get sound => _('Son', 'Sound');
  String get parental => _('Contrôle parental', 'Parental control');
  String get quality => _('Qualité', 'Quality');
  List<String> get qualities => _fr ? const ['Bas', 'Moyen', 'Élevé'] : const ['Low', 'Medium', 'High'];
  String get qualityHint => _('Bas : le plus fluide. Élevé : ombres de lune, reflets et occlusion ambiante.', 'Low: smoothest. High: moon shadows, reflections and ambient occlusion.');
  String get language => _('Langue', 'Language');
  String get camera => _('Caméra', 'Camera');
  List<String> get cameras => _fr ? const ['3e personne', '1re personne'] : const ['Third person', 'First person'];
  String get hud => _('Affichage tête haute', 'Head-up display');
  List<String> get hudModes => _fr ? const ['Discret', 'Complet'] : const ['Discreet', 'Always on'];
  String get sensitivity => _('Sensibilité du regard', 'Look sensitivity');
  String get invertY => _('Inverser l’axe vertical', 'Invert vertical look');
  String get aimAssist => _('Aide à la visée', 'Aim assist');
  String get leftHanded => _('Disposition pour gaucher', 'Left-handed layout');
  String get vibration => _('Vibrations', 'Vibration');
  String get buttonScale => _('Taille des boutons', 'Button size');
  String get buttonOpacity => _('Opacité des boutons', 'Button opacity');
  String get moveButtons => _('Déplacer les boutons', 'Move the buttons');
  String get moveHint => _('Faites glisser chaque bouton où vous le voulez.', 'Drag each button to where you want it.');
  String get reset => _('Réinitialiser', 'Reset');
  String get done => _('Terminé', 'Done');
  String get music => _('Musique', 'Music');
  String get effects => _('Effets et ambiance', 'Effects and ambience');
  String get gentleMode => _('Mode adouci', 'Gentle mode');
  String get dailyLimit => _('Temps de jeu par jour', 'Play time per day');
  String minutes(int n) => n == 0 ? _('Illimité', 'No limit') : '$n min';
  String get pin => _('Code parental', 'Parental PIN');
  String get setPin => _('Définir un code', 'Set a PIN');
  String get removePin => _('Supprimer le code', 'Remove the PIN');
  String get enterPin => _('Entrez le code parental', 'Enter the parental PIN');
  String get choosePin => _('Choisissez un code à 4 chiffres', 'Choose a 4-digit PIN');
  String get wrongPin => _('Code incorrect. Réessayez.', 'Wrong PIN. Try again.');
  String get timeUp => _('Temps de jeu écoulé', 'Play time is over');
  String get timeUpHint => _('La limite fixée pour aujourd’hui est atteinte.', 'Today’s limit has been reached.');
  String get moreTime => _('Accorder plus de temps', 'Allow more time');

  String get fire => _('Tirer', 'Fire');
  String get aim => _('Viser', 'Aim');
  String get reload => _('Recharger', 'Reload');
  String get sprint => _('Courir', 'Sprint');
  String get heal => _('Se soigner', 'Heal');
  String get light => _('Lampe torche', 'Flashlight');
  String get vision => _('Vision d’infection', 'Infection vision');
  String get interact => _('Interagir', 'Interact');
  String get move => _('Se déplacer', 'Move');
  String get look => _('Regarder', 'Look');
  String get pauseKey => _('Pause', 'Pause');
  String get touch => _('Tactile', 'Touch');
  String get keyboard => _('Clavier', 'Keyboard');
  String get leftStick => _('Manche virtuel', 'Virtual stick');
  String get dragScreen => _('Glisser sur l’écran', 'Drag on the screen');
  String get button => _('Bouton', 'Button');
  String get visionTip => _('La vision montre les infectés, leurs traces et les réserves cachées.', 'Vision reveals the infected, their tracks and hidden supplies.');
}
