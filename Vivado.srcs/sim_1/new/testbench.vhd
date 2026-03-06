LIBRARY ieee;
USE ieee.std_logic_1164.ALL;

ENTITY testbench IS
END testbench;

ARCHITECTURE structure OF testbench IS

--Declaration du composant UUT (Unit Under Test)
COMPONENT nanoControleur 
		PORT(
			clk_i : IN std_logic;
            reset_i : IN std_logic;
            port_a_i : IN std_logic_vector(7 downto 0);
            port_a_o : OUT std_logic_vector(7 downto 0);
            port_b_i : IN std_logic_vector(7 downto 0);
            port_b_o : OUT std_logic_vector(7 downto 0)
			);
END COMPONENT;

--Signaux locaux pour instanciation composant UUT
--Inputs
SIGNAL clk_i : std_logic;
SIGNAL reset_i : std_logic;
SIGNAL port_a_i : std_logic_vector(7 downto 0);
SIGNAL port_b_i : std_logic_vector(7 downto 0);
--Outputs
SIGNAL port_a_o : std_logic_vector(7 downto 0);
SIGNAL port_b_o : std_logic_vector(7 downto 0);

--signaux propres au testbench
SIGNAL sim_end      : BOOLEAN   := FALSE;
SIGNAL mark_error   : std_logic := '0';
SIGNAL error_number : INTEGER   := 0;
SIGNAL clk_gen      : std_logic := '0';


-- Constante pour le temps d'attente maximum d'une boucle du processeur
CONSTANT MAX_LOOP_CYCLES : INTEGER := 200;
-- Arithmétique:
-- Le séquenceur nécessite 3 cycles d'horloge par instruction (FETCH, DECODE, EXECUTE).
-- Le chemin le plus long dans la ROM correspond à l'affichage du caractère 'F' (15).
-- Ce chemin exécute 48 instructions (Initialisation: 5, Masquage, décallage de bits: 6, Boucle DEC/BZ1 de: 15x2=31, Affichage et loop: 6).
-- Temps minimum théorique : 48 instructions * 3 cycles = 144 cycles.
-- La constante est fixée à 200 cycles pour inclure une marge de sécurité en cas de futurs ajouts d'instructions dans la ROM sans casser les tests.

BEGIN

--Intanciation du composant UUT
uut: nanoControleur 
		PORT MAP(
				clk_i => clk_i,
				reset_i => reset_i,
				port_a_i => port_a_i,
				port_b_i => port_b_i,
				port_a_o => port_a_o,
				port_b_o => port_b_o
				);

--********** PROCESS "clk_gengen" **********
clk_gengen: PROCESS
  BEGIN
  IF sim_end = FALSE THEN
    clk_gen <= '1', '0' AFTER 1 ns;
    -- clock activated
    clk_i     <= '1', '0' AFTER 5 ns, '1' AFTER 17 ns;
    wait for 25 ns;
  ELSE
    wait;
  END IF;
END PROCESS;

--********** PROCESS "run" **********
run: PROCESS

  PROCEDURE sim_cycle(num : IN integer) IS
  BEGIN
    FOR index IN 1 TO num LOOP
      wait until clk_gen'EVENT AND clk_gen = '1';
    END LOOP;
  END sim_cycle;

  --********** PROCEDURE "init" **********
  --fixer toutes les entrees du module   tester (DUT) sauf clk
  PROCEDURE init IS
  BEGIN
    reset_i <= '0'; -- reset actif (asynchrone, actif bas)
    port_a_i <= "00000010"; -- valeur arbitraire (2) sur Dilswitch 1 pour tester l'isolation du reset
    port_b_i <= "00000011";	-- valeur arbitraire (3) sur Dilswitch 2 pour tester l'isolation du reset			
  END init;

  --********** PROCEDURE "test_signal" **********
  PROCEDURE test_signal(signal_test, value: IN std_logic; erreur : IN integer) IS 
	BEGIN
	   IF signal_test/= value THEN
         	mark_error <= '1', '0' AFTER 1 ns;
         	error_number <= erreur;
         	ASSERT FALSE REPORT "Etat du signal non correct" SEVERITY WARNING;
	   END IF;
  END test_signal;

 --********** PROCEDURE "test_vecteur" **********
  PROCEDURE test_vecteur(signal_test, value: IN std_logic_vector(7 DOWNTO 0); erreur : IN integer) IS 
	BEGIN
	   IF signal_test/= value THEN
         	mark_error <= '1', '0' AFTER 1 ns;
         	error_number <= erreur;
         	ASSERT FALSE REPORT "Etat du signal non correct" SEVERITY WARNING;
	   END IF;
  END test_vecteur;


BEGIN --debut de la simulation temps t=0ns

	init;  --appel procedure init
	ASSERT FALSE REPORT "la simulation est en cours" SEVERITY NOTE;
	--debut des tests
    		    
    -----------------------------------------------------------------
    -- Test 1 : Phase d'initialisation
    -- Horloge:
           sim_cycle(MAX_LOOP_CYCLES);
    -- Etats connus:
           -- reset actif
           -- Dilswitch 1 = 2   
           -- Dilswitch 2 = 3
    -- Etats a verifier:
           test_vecteur(port_a_o,"00000000",1); -- Bargraphe 1 = 0
           test_vecteur(port_b_o,"00000000",2); -- 7Seg (port_b_o) == OFF
       
    -----------------------------------------------------------------
    -- Test 2 : Addition sans carry
    -- Changements:
           reset_i <= '1'; -- reset inactif
    -- Horloge:
           sim_cycle(MAX_LOOP_CYCLES);
    -- Etats connus:
           -- reset inactif
           -- Dilswitch 1 = 2 
           -- Dilswitch 2 = 3
    -- Etats a verifier:
            test_vecteur(port_a_o,"00000101",3); -- Bargraphe 1 == 5
            test_vecteur(port_b_o,"00000000",4); -- 7Seg == OFF
           
    -----------------------------------------------------------------
    -- Test 3 : Addition avec carry (test   la limite exacte)
    -- Changements:
            port_a_i <= "11111111"; -- Dilswitch 1 = 255
            port_b_i <= "00000001"; -- Dilswitch 2 = 1 
                                    -- 255 + 1 = 256 -> d passement 8 bits -> carry == 1
    -- Horloge:
           sim_cycle(MAX_LOOP_CYCLES);
    -- Etats connus:
           -- reset inactif
           -- Dilswitch 1 = 255
           -- Dilswitch 2 = 1
    -- Etats a verifier:
           test_vecteur(port_a_o,"00000000",5); -- Bargraphe 1 == 0 (le reste sur 8 bits)
           test_vecteur(port_b_o,"10111001",6); -- 7Seg == "C"
           
    -----------------------------------------------------------------
    -- Test 4 : DS2 = 0 (Affichage Hexadecimale valeur max sans carry)
    -- Changements: 
            port_a_i <= "11111111"; -- Dilswitch 1 = 255
            port_b_i <= "00000000"; -- Dilswitch 2 = 0    
    -- Horloge:
           sim_cycle(MAX_LOOP_CYCLES);
    -- Etats connus:
           -- reset inactif
           -- Dilswitch 1 = 255
           -- Dilswitch 2 = 0
    -- Etats a verifier:
           test_vecteur(port_a_o,"11111111",7); -- Bargraphe 1 == 0 (le reste sur 8 bits)
           test_vecteur(port_b_o,"11110001",8); -- 7Seg == "F"
           
    -----------------------------------------------------------------
    -- Test 5 : DS2 = 0 (Affichage Hexadecimale valeur interm diaire -> 4bits poid fort sur 7seg)
    -- Changements:
            port_a_i <= "01011010"; -- Dilswitch 1 = 255
    -- Horloge:
           sim_cycle(MAX_LOOP_CYCLES);
    -- Etats connus:
           -- reset inactif
           -- Dilswitch 1 = 90
           -- Dilswitch 2 = 0
    -- Etats a verifier:
           test_vecteur(port_a_o,"01011010",9); -- Bargraphe 1 == 90
           test_vecteur(port_b_o,"11101101",10); -- 7Seg == "5"

    -----------------------------------------------------------------
    -- Test 6 : Retour   l'addition (v rifier la transition d' tat)
    -- Changements :
           port_a_i <= "00001010"; -- Dilswitch 1 = 10
           port_b_i <= "00001010"; -- Dilswitch 2 = 10
    -- Horloge:
           sim_cycle(MAX_LOOP_CYCLES);
    -- Etats connus:
           -- reset inactif
           -- Dilswitch 1 = 10
           -- Dilswitch 2 = 10
    -- Etats a verifier:
           test_vecteur(port_a_o,"00010100",11); -- Bargraphe 1 == 20
           test_vecteur(port_b_o,"00000000",12); -- 7Seg == OFF
           
    -----------------------------------------------------------------
    -- Test 7 : v rification du reset prioritaire sur 7seg et Bargraphe 1
    -- Changements:
           port_a_i <= "11110000"; -- Dilswitch 1 = 240
           port_b_i <= "00001010"; -- Dilswitch 2 = 10
           reset_i <= '0'; -- reset actif
    -- Horloge :
           sim_cycle(MAX_LOOP_CYCLES);
    -- Etats connus:
           -- reset actif
           -- Dilswitch 1 = 255
           -- Dilswitch 2 = 10
    -- Etats a verifier:
           test_vecteur(port_a_o,"00000000",13); -- Bargraphe 1 == 0 
           test_vecteur(port_b_o,"00000000",14); -- 7Seg == OFF
           
    -----------------------------------------------------------------
    -- Test 8 : Afficher 0 sur 7seg et Bargraphe 1
    -- Changements:
           port_a_i <= "00001111"; -- Dilswitch 1 = 15
           port_b_i <= "00000000"; -- Dilswitch 2 = 0
           reset_i <= '1'; -- reset inactif
    -- Horloge:
           sim_cycle(MAX_LOOP_CYCLES);
    -- Etats connus:
           -- reset inactif
           -- Dilswitch 1 = 15
           -- Dilswitch 2 = 0
    -- Etats a verifier:
           test_vecteur(port_a_o,"00001111",15); -- Bargraphe 1 == 15 
           test_vecteur(port_b_o,"10111111",16); -- 7Seg == "0"
           
    -----------------------------------------------------------------
    -- Test 9 : Limite sur Bagraphe 1 sans carry
    -- Changements:
           port_a_i <= "10000000"; -- Dilswitch 1 = 128
           port_b_i <= "01111111"; -- Dilswitch 2 = 127
    -- Horloge:
           sim_cycle(MAX_LOOP_CYCLES);
    -- Etats connus:
           -- reset inactif
           -- Dilswitch 1 = 128
           -- Dilswitch 2 = 127
    -- Etats a verifier:
           test_vecteur(port_a_o,"11111111",17); -- Bargraphe 1 == 255 
           test_vecteur(port_b_o,"00000000",18); -- 7Seg == OFF
           
    -----------------------------------------------------------------
    -- Test 10 : Débordement à 257 (Reste 1 avec carry)
    -- Changements:
           port_a_i <= "11111111"; -- Dilswitch 1 = 255
           port_b_i <= "00000010"; -- Dilswitch 2 = 2
    -- Horloge:
           sim_cycle(MAX_LOOP_CYCLES);
    -- Etats connus:
           -- reset inactif
           -- Dilswitch 1 = 255
           -- Dilswitch 2 = 2
    -- Etats a verifier:
           test_vecteur(port_a_o,"00000001",19); -- Bargraphe 1 == 1 (257 - 256)
           test_vecteur(port_b_o,"10111001",20); -- 7Seg == "C"

    -----------------------------------------------------------------
    -- Test 11 : Valeurs input maximum
    -- Changements:
           port_a_i <= "11111111"; -- Dilswitch 1 = 255
           port_b_i <= "11111111"; -- Dilswitch 2 = 255
    -- Horloge:
           sim_cycle(MAX_LOOP_CYCLES);
    -- Etats connus:
           -- reset inactif
           -- Dilswitch 1 = 255
           -- Dilswitch 2 = 255
    -- Etats a verifier:
           test_vecteur(port_a_o,"11111110",21); -- Bargraphe 1 == 254 (510 - 256)
           test_vecteur(port_b_o,"10111001",22); -- 7Seg == "C"
                 
    -- FIXME TAH Manque un test ou l'on est à 257 après addition  pour être sur que ça recommence à 1 malgré le carry et pk pas le 255+255 aussi 
    -- (sert à rien mais vérifie en plus que tout fonctionne)
    -- => FIXED, test 10 et 11
    
    -- REFLEXION TAH, SVG Est-ce qu'il faut toujours faire 200 cycles ou on fait uniquement le nécessaie ?
        -- ==> ajout CONST (ligne 38)
    -- Plus chiant je l'accord mais plus correct. Peut-être demander à la prof
        -- ==> Demander (mail ou attendre mardi ?)
    -- Si on conserve tel quel, il faut documenter le pk du comment et peut-être même mettre une const dans les tests pour pouvoir changer facilement les cycles d'horloge
        -- ==> Ajout const & commentaires d'expliquation (ligne 38)
        
     -- REFLEXION TAH, SVG Est-ce que l'ordre des tests est le bon ? Faudrait-il initaliser avec deux valeur arbitraires plus grande pour vérifier d'autres scénarios avec le reset actif ?
    
     -- FIXME TAH, SVG Chez TAH, certains accents (e aigu) ont sauté (cf ligne 206 "V rification" au lieu de "Vérification", à verifier et corriger avant envoie final
     
	sim_end <= TRUE;
	wait;

END PROCESS;

END;
