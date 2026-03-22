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
            port_b_o : OUT std_logic_vector(7 downto 0);
            port_c_i : IN std_logic_vector(7 downto 0);
            port_c_o : OUT std_logic_vector(7 downto 0)
			);
END COMPONENT;

--Signaux locaux pour instanciation composant UUT
--Inputs
SIGNAL clk_i : std_logic;
SIGNAL reset_i : std_logic;
SIGNAL port_a_i : std_logic_vector(7 downto 0);
SIGNAL port_b_i : std_logic_vector(7 downto 0);
SIGNAL port_c_i : std_logic_vector(7 downto 0);
--Outputs
SIGNAL port_a_o : std_logic_vector(7 downto 0);
SIGNAL port_b_o : std_logic_vector(7 downto 0);
SIGNAL port_c_o : std_logic_vector(7 downto 0);

--signaux propres au testbench
SIGNAL sim_end      : BOOLEAN   := FALSE;
SIGNAL mark_error   : std_logic := '0';
SIGNAL error_number : INTEGER   := 0;
SIGNAL clk_gen      : std_logic := '0';


-- Constante pour le temps d'attente maximum d'une boucle du processeur
CONSTANT MAX_LOOP_CYCLES : INTEGER := 11000;
-- Arithmetique:
-- Le séquenceur necessite 3 cycles d'horloge par instruction (FETCH, DECODE, EXECUTE).
-- Le chemin le plus long dans la ROM correspond à l'affichage du caractere "F" (15).
-- Ce chemin execute 82 instructions (Initialisation: 5, Masquage, decallage de bits: 6, Boucle DEC/BZ1: 15x2=31, Affichage et loop: 6).
-- Temps minimum theorique : 82 instructions * 3 cycles = 246 cycles.
-- Auxquel il faut ajouter les 4 * 256 * 2 instructions * 3 cycles pour que les leds s'allument correctement.
-- On double ce minimum pour eviter le débordement du test precedent sur le nouveau test : ~5500 cycles * 2  = 11000 cycles
-- La constante est fixee à 500 cycles pour inclure une marge de sécurite en cas de futurs ajouts d'instructions dans la ROM sans casser les tests.

--FIXME TAH, SVG : corriger aithmetique une fois la ROM finalisee
--FIXME SVG C'est la merde avec les 11000 c'est "long"
BEGIN

--Intanciation du composant UUT
uut: nanoControleur 
		PORT MAP(
				clk_i => clk_i,
				reset_i => reset_i,
				port_a_i => port_a_i,
				port_b_i => port_b_i,
				port_c_i => port_c_i,
				port_a_o => port_a_o,
				port_b_o => port_b_o,
				port_c_o => port_c_o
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
    port_c_i <= "00010000";	-- valeur arbitraire (1) sur Boutons pour tester l'isolation du reset			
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
    -- Test 1 : Reset actif demarrage
    -- Horloge:
           sim_cycle(MAX_LOOP_CYCLES);
    -- Etats connus:
           -- reset actif
           -- Dilswitch 1 = 2   
           -- Dilswitch 2 = 3
           -- Boutons = 0001
    -- Etats a verifier:
           test_vecteur(port_a_o,"00000000",1); -- Bargraphe 1 = 0
           test_vecteur(port_b_o,"00000000",2); -- 7Seg (port_b_o) == OFF
           test_vecteur(port_c_o,"00000000",3); -- Leds rouges (D4/D3/D2/D1) == OFF/OFF/OFF/OFF
           
       
    -----------------------------------------------------------------
    -- Test 2 : Etat par defaut sans reset
    -- Changements:
           reset_i <= '1'; -- reset inactif
           port_c_i <= "00000000"; -- Boutons poussoirs = 0000
    -- Horloge:
           sim_cycle(MAX_LOOP_CYCLES);
    -- Etats connus:
           -- reset inactif
           -- Dilswitch 1 = 2 
           -- Dilswitch 2 = 3
           -- Boutons = 0000
    -- Etats a verifier:
            test_vecteur(port_a_o,"11111111",4); -- Bargraphe 1 == tout ON
            test_vecteur(port_b_o,"01000000",5); -- 7Seg == '-'
            test_vecteur(port_c_o,"11111111",6); -- Leds rouges (D4/D3/D2/D1) == ON/ON/ON/ON, 7segs1-4 ON
                                               
           
    -----------------------------------------------------------------
    -- Test 3.0 : affichage 7seg '0'
    -- Changements:
            port_a_i <= "11110000"; -- Dilswitch 1 = 240
            port_c_i <= "00000001"; -- Boutons poussoirs = 0001                          
    -- Horloge:
           sim_cycle(MAX_LOOP_CYCLES);
    -- Etats connus:
           -- reset inactif
           -- Dilswitch 1 = 240
           -- Dilswitch 2 = 3
           -- Boutons poussoirs = 0001
    -- Etats a verifier:
           test_vecteur(port_a_o,"00000011",7); -- Bargraphe 1 == 3 (port_b_i)
           test_vecteur(port_b_o,"00111111",8); -- 7Seg == "0"
           test_vecteur(port_c_o,"00010001",9); -- Leds rouges (D4/D3/D2/D1) == OFF/OFF/OFF/ON
           
    -----------------------------------------------------------------
    -- Test 3.1 : affichage 7seg '1'
    -- Changements:
            port_a_i <= "11110001"; -- Dilswitch 1 = 241
    -- Horloge:
           sim_cycle(MAX_LOOP_CYCLES);
    -- Etats connus:
           -- reset inactif
           -- Dilswitch 1 = 241
           -- Dilswitch 2 = 3
           -- Boutons poussoirs = 0001
    -- Etats a verifier:
           test_vecteur(port_a_o,"00000011",10); -- Bargraphe 1 == 3 (port_b_i)
           test_vecteur(port_b_o,"00000110",11); -- 7Seg == "1"
           test_vecteur(port_c_o,"00010001",12); -- Leds rouges (D4/D3/D2/D1) == OFF/OFF/OFF/ON
           
    -----------------------------------------------------------------        
    -- Test 3.2 : affichage 7seg '2'
    -- Changements:
            port_a_i <= "11110010"; -- Dilswitch 1 = 242
    -- Horloge:
           sim_cycle(MAX_LOOP_CYCLES);
    -- Etats connus:
           -- reset inactif
           -- Dilswitch 1 = 242
           -- Dilswitch 2 = 3
           -- Boutons poussoirs = 0001
    -- Etats a verifier:
           test_vecteur(port_a_o,"00000011",13); -- Bargraphe 1 == 3 (port_b_i)
           test_vecteur(port_b_o,"01011011",14); -- 7Seg == "2"
           test_vecteur(port_c_o,"00010001",15); -- Leds rouges (D4/D3/D2/D1) == OFF/OFF/OFF/ON
  
    -----------------------------------------------------------------        
    -- Test 3.3 : affichage 7seg '3'
    -- Changements:
            port_a_i <= "11110011"; -- Dilswitch 1 = 243
    -- Horloge:
           sim_cycle(MAX_LOOP_CYCLES);
    -- Etats connus:
           -- reset inactif
           -- Dilswitch 1 = 243
           -- Dilswitch 2 = 3
           -- Boutons poussoirs = 0001
    -- Etats a verifier:
           test_vecteur(port_a_o,"00000011",16); -- Bargraphe 1 == 3 (port_b_i)
           test_vecteur(port_b_o,"01001111",17); -- 7Seg == "3"
           test_vecteur(port_c_o,"00010001",18); -- Leds rouges (D4/D3/D2/D1) == OFF/OFF/OFF/ON   
 
    -----------------------------------------------------------------        
    -- Test 3.4 : affichage 7seg '4'
    -- Changements:
            port_a_i <= "11110100"; -- Dilswitch 1 = 244
    -- Horloge:
           sim_cycle(MAX_LOOP_CYCLES);
    -- Etats connus:
           -- reset inactif
           -- Dilswitch 1 = 244
           -- Dilswitch 2 = 3
           -- Boutons poussoirs = 0001
    -- Etats a verifier:
           test_vecteur(port_a_o,"00000011",19); -- Bargraphe 1 == 3 (port_b_i)
           test_vecteur(port_b_o,"01100110",20); -- 7Seg == "4"
           test_vecteur(port_c_o,"00010001",21); -- Leds rouges (D4/D3/D2/D1) == OFF/OFF/OFF/ON
           
    -----------------------------------------------------------------        
    -- Test 3.5 : affichage 7seg '5'
    -- Changements:
            port_a_i <= "11110101"; -- Dilswitch 1 = 245
    -- Horloge:
           sim_cycle(MAX_LOOP_CYCLES);
    -- Etats connus:
           -- reset inactif
           -- Dilswitch 1 = 245
           -- Dilswitch 2 = 3
           -- Boutons poussoirs = 0001
    -- Etats a verifier:
           test_vecteur(port_a_o,"00000011",22); -- Bargraphe 1 == 3 (port_b_i)
           test_vecteur(port_b_o,"01101101",23); -- 7Seg == "5"
           test_vecteur(port_c_o,"00010001",24); -- Leds rouges (D4/D3/D2/D1) == OFF/OFF/OFF/ON
           
    -----------------------------------------------------------------        
    -- Test 3.6 : affichage 7seg '6'
    -- Changements:
            port_a_i <= "11110110"; -- Dilswitch 1 = 246
    -- Horloge:
           sim_cycle(MAX_LOOP_CYCLES);
    -- Etats connus:
           -- reset inactif
           -- Dilswitch 1 = 246
           -- Dilswitch 2 = 3
           -- Boutons poussoirs = 0001
    -- Etats a verifier:
           test_vecteur(port_a_o,"00000011",25); -- Bargraphe 1 == 3 (port_b_i)
           test_vecteur(port_b_o,"01111101",26); -- 7Seg == "6"
           test_vecteur(port_c_o,"00010001",27); -- Leds rouges (D4/D3/D2/D1) == OFF/OFF/OFF/ON
    -----------------------------------------------------------------        
    
    -- Test 3.7 : affichage 7seg '7'
    -- Changements:
            port_a_i <= "11110111"; -- Dilswitch 1 = 247
    -- Horloge:
           sim_cycle(MAX_LOOP_CYCLES);
    -- Etats connus:
           -- reset inactif
           -- Dilswitch 1 = 247
           -- Dilswitch 2 = 3
           -- Boutons poussoirs = 0001
    -- Etats a verifier:
           test_vecteur(port_a_o,"00000011",28); -- Bargraphe 1 == 3 (port_b_i)
           test_vecteur(port_b_o,"00000111",29); -- 7Seg == "7"
           test_vecteur(port_c_o,"00010001",30); -- Leds rouges (D4/D3/D2/D1) == OFF/OFF/OFF/ON
    
    -----------------------------------------------------------------        
    -- Test 3.8 : affichage 7seg '8'
    -- Changements:
            port_a_i <= "11111000"; -- Dilswitch 1 = 248
    -- Horloge:
           sim_cycle(MAX_LOOP_CYCLES);
    -- Etats connus:
           -- reset inactif
           -- Dilswitch 1 = 248
           -- Dilswitch 2 = 3
           -- Boutons poussoirs = 0001
    -- Etats a verifier:
           test_vecteur(port_a_o,"00000011",31); -- Bargraphe 1 == 3 (port_b_i)
           test_vecteur(port_b_o,"01111111",32); -- 7Seg == "8"
           test_vecteur(port_c_o,"00010001",33); -- Leds rouges (D4/D3/D2/D1) == OFF/OFF/OFF/ON
    
    -----------------------------------------------------------------        
    -- Test 3.9 : affichage 7seg '9'
    -- Changements:
            port_a_i <= "11111001"; -- Dilswitch 1 = 249
    -- Horloge:
           sim_cycle(MAX_LOOP_CYCLES);
    -- Etats connus:
           -- reset inactif
           -- Dilswitch 1 = 249
           -- Dilswitch 2 = 3
           -- Boutons poussoirs = 0001
    -- Etats a verifier:
           test_vecteur(port_a_o,"00000011",34); -- Bargraphe 1 == 3 (port_b_i)
           test_vecteur(port_b_o,"01101111",35); -- 7Seg == "9"
           test_vecteur(port_c_o,"00010001",36); -- Leds rouges (D4/D3/D2/D1) == OFF/OFF/OFF/ON
           
    -----------------------------------------------------------------        
    -- Test 3.10 : affichage 7seg 'A'
    -- Changements:
            port_a_i <= "11111010"; -- Dilswitch 1 = 250
    -- Horloge:
           sim_cycle(MAX_LOOP_CYCLES);
    -- Etats connus:
           -- reset inactif
           -- Dilswitch 1 = 250
           -- Dilswitch 2 = 3
           -- Boutons poussoirs = 0001
    -- Etats a verifier:
           test_vecteur(port_a_o,"00000011",37); -- Bargraphe 1 == 3 (port_b_i)
           test_vecteur(port_b_o,"01110111",38); -- 7Seg == "A"
           test_vecteur(port_c_o,"00010001",39); -- Leds rouges (D4/D3/D2/D1) == OFF/OFF/OFF/ON
    
    -----------------------------------------------------------------        
    -- Test 3.11 : affichage 7seg 'b'
    -- Changements:
            port_a_i <= "11111011"; -- Dilswitch 1 = 251
    -- Horloge:
           sim_cycle(MAX_LOOP_CYCLES);
    -- Etats connus:
           -- reset inactif
           -- Dilswitch 1 = 251
           -- Dilswitch 2 = 3
           -- Boutons poussoirs = 0001
    -- Etats a verifier:
           test_vecteur(port_a_o,"00000011",40); -- Bargraphe 1 == 3 (port_b_i)
           test_vecteur(port_b_o,"01111100",41); -- 7Seg == "b"
           test_vecteur(port_c_o,"00010001",42); -- Leds rouges (D4/D3/D2/D1) == OFF/OFF/OFF/ON
           
    -----------------------------------------------------------------        
    -- Test 3.12 : affichage 7seg 'c'
    -- Changements:
            port_a_i <= "11111100"; -- Dilswitch 1 = 252
    -- Horloge:
           sim_cycle(MAX_LOOP_CYCLES);
    -- Etats connus:
           -- reset inactif
           -- Dilswitch 1 = 252
           -- Dilswitch 2 = 3
           -- Boutons poussoirs = 0001
    -- Etats a verifier:
           test_vecteur(port_a_o,"00000011",43); -- Bargraphe 1 == 3 (port_b_i)
           test_vecteur(port_b_o,"00111001",44); -- 7Seg == "C"
           test_vecteur(port_c_o,"00010001",45); -- Leds rouges (D4/D3/D2/D1) == OFF/OFF/OFF/ON
           
    -----------------------------------------------------------------        
    -- Test 3.13 : affichage 7seg 'd'
    -- Changements:
            port_a_i <= "11111101"; -- Dilswitch 1 = 253
    -- Horloge:
           sim_cycle(MAX_LOOP_CYCLES);
    -- Etats connus:
           -- reset inactif
           -- Dilswitch 1 = 253
           -- Dilswitch 2 = 3
           -- Boutons poussoirs = 0001
    -- Etats a verifier:
           test_vecteur(port_a_o,"00000011",46); -- Bargraphe 1 == 3 (port_b_i)
           test_vecteur(port_b_o,"01011110",47); -- 7Seg == "d"
           test_vecteur(port_c_o,"00010001",48); -- Leds rouges (D4/D3/D2/D1) == OFF/OFF/OFF/ON
    
    
    -----------------------------------------------------------------        
    -- Test 3.14 : affichage 7seg 'E'
    -- Changements:
            port_a_i <= "11111110"; -- Dilswitch 1 = 254
    -- Horloge:
           sim_cycle(MAX_LOOP_CYCLES);
    -- Etats connus:
           -- reset inactif
           -- Dilswitch 1 = 254
           -- Dilswitch 2 = 3
           -- Boutons poussoirs = 0001
    -- Etats a verifier:
           test_vecteur(port_a_o,"00000011",49); -- Bargraphe 1 == 3 (port_b_i)
           test_vecteur(port_b_o,"01111001",50); -- 7Seg == "E"
           test_vecteur(port_c_o,"00010001",51); -- Leds rouges (D4/D3/D2/D1) == OFF/OFF/OFF/ON
           
    -----------------------------------------------------------------               
    -- Test 3.15 : affichage 7seg 'F'
    -- Changements:
            port_a_i <= "11111111"; -- Dilswitch 1 = 255
    -- Horloge:
           sim_cycle(MAX_LOOP_CYCLES);
    -- Etats connus:
           -- reset inactif
           -- Dilswitch 1 = 255
           -- Dilswitch 2 = 3
           -- Boutons poussoirs = 0001
    -- Etats a verifier:
           test_vecteur(port_a_o,"00000011",52); -- Bargraphe 1 == 3 (port_b_i)
           test_vecteur(port_b_o,"01110001",53); -- 7Seg == "F"
           test_vecteur(port_c_o,"00010001",54); -- Leds rouges (D4/D3/D2/D1) == OFF/OFF/OFF/ON
    
    ----------------------------------------------------------------
    -- Test 4: Etat "0010", DS1 sur Bargraphe 1, MSB DS2 sur 7seg2
    -- Changements:
            port_a_i <= "10101010"; -- Dilswitch 1 = 170
            port_b_i <= "11000000"; -- Dilswitch 2 = 192
            port_c_i <= "00000010"; -- Boutons poussoirs = 0010
    -- Horloge:
           sim_cycle(MAX_LOOP_CYCLES);
    -- Etats connus:
           -- reset inactif
           -- Dilswitch 1 = 170
           -- Dilswitch 2 = 192
           -- Boutons poussoirs = 0010
    -- Etats a verifier:
           test_vecteur(port_a_o,"10101010",55); -- Bargraphe 1 == 170 (port_a_i)
           test_vecteur(port_b_o,"00111001",56); -- 7Seg == "C"
           test_vecteur(port_c_o,"00100010",57); -- Leds rouges (D4/D3/D2/D1) == OFF/OFF/ON/OFF
           
    ----------------------------------------------------------------
    -- Test 5: Etat "0010", DS1 sur Bargraphe 1, MSB DS2 sur 7seg2, test aux limites
    -- Changements:
            port_a_i <= "00000000"; -- Dilswitch 1 = 0
            port_b_i <= "00001111"; -- Dilswitch 2 = 15
            port_c_i <= "00000010"; -- Boutons poussoirs = 0010
    -- Horloge:
           sim_cycle(MAX_LOOP_CYCLES);
    -- Etats connus:
           -- reset inactif
           -- Dilswitch 1 = 0
           -- Dilswitch 2 = 15
           -- Boutons poussoirs = 0010
    -- Etats a verifier:
           test_vecteur(port_a_o,"00000000",58); -- Bargraphe 1 == OFF
           test_vecteur(port_b_o,"00111111",59); -- 7Seg == "0"
           test_vecteur(port_c_o,"00100010",60); -- Leds rouges (D4/D3/D2/D1) == OFF/OFF/ON/OFF
 
    ----------------------------------------------------------------
    -- Test 6.1: Etat "0100", multiplexage des afficheurs, 7Seg1 ON others OFF
    -- Changements:
            port_a_i <= "00010010"; -- Dilswitch 1 = 18
            port_b_i <= "00110100"; -- Dilswitch 2 = 52
            port_c_i <= "00000100"; -- Boutons poussoirs = 0100
    -- Horloge:
           sim_cycle(40); --FIXME SVG TAH MAGIC NUMBER XD
           -- FIXME : SVG : si tu as intégrer la boucle d'attente en ram :
           --FOR i IN 1 TO 5000 LOOP
               --EXIT WHEN port_c_o(7 downto 0) = "0001";
               --sim_cycle(1);
           --END LOOP;
    -- Etats connus:
           -- reset inactif
           -- Dilswitch 1 = 18
           -- Dilswitch 2 = 52
           -- Boutons poussoirs = 0100
    -- Etats a verifier:
           test_vecteur(port_a_o,"00000000",61); -- Bargraphe 1 == OFF
           test_vecteur(port_b_o,"00000110",62); -- 7Seg == "1" (MSB DS1)
           test_vecteur(port_c_o,"01000001",63); -- Leds rouges (D4/D3/D2/D1) == OFF/ON/OFF/OFF, 7seg1 = ON (....0001)
           
    -- Test 6.2: Etat "0100", multiplexage des afficheurs, 7Seg2 ON others OFF
    -- Horloge:
           sim_cycle(40); --FIXME SVG TAH MAGIC NUMBER XD
           -- FIXME : SVG : si tu as intégrer la boucle d'attente en ram :
           --FOR i IN 1 TO 5000 LOOP
               --EXIT WHEN port_c_o(7 downto 0) = "0010";
               --sim_cycle(1);
           --END LOOP;
    -- Etats a verifier:
           test_vecteur(port_a_o,"00000000",64); -- Bargraphe 1 == OFF
           test_vecteur(port_b_o,"01011011",65); -- 7Seg == "2" (LSB DS1)
           test_vecteur(port_c_o,"01000010",66); -- Leds rouges (D4/D3/D2/D1) == OFF/ON/OFF/OFF, 7seg2 = ON (....0010)
           
   -- Test 6.3: Etat "0100", multiplexage des afficheurs, 7Seg3 ON others OFF
    -- Horloge:
           sim_cycle(40); --FIXME SVG TAH MAGIC NUMBER XD
           -- FIXME : SVG : si tu as intégrer la boucle d'attente en ram :
           --FOR i IN 1 TO 5000 LOOP
               --EXIT WHEN port_c_o(7 downto 0) = "0100";
               --sim_cycle(1);
           --END LOOP;
    -- Etats a verifier:
           test_vecteur(port_a_o,"00000000",67); -- Bargraphe 1 == OFF
           test_vecteur(port_b_o,"01001111",68); -- 7Seg == "3" (MSB DS2)
           test_vecteur(port_c_o,"01000100",69); -- Leds rouges (D4/D3/D2/D1) == OFF/ON/OFF/OFF, 7seg3 = ON (....0100)  
           
   -- Test 6.4: Etat "0100", multiplexage des afficheurs, 7Seg4 ON others OFF
    -- Horloge:
           sim_cycle(40); --FIXME SVG TAH MAGIC NUMBER XD
           -- FIXME : SVG : si tu as intégrer la boucle d'attente en ram :
           --FOR i IN 1 TO 5000 LOOP
               --EXIT WHEN port_c_o(7 downto 0) = "1000XXXX";
               --sim_cycle(1);
           --END LOOP;
    -- Etats a verifier:
           test_vecteur(port_a_o,"00000000",70); -- Bargraphe 1 == OFF
           test_vecteur(port_b_o,"01100110",71); -- 7Seg == "4" (LSB DS2)
           test_vecteur(port_c_o,"01001000",72); -- Leds rouges (D4/D3/D2/D1) == OFF/ON/OFF/OFF, 7seg4 = ON (....1000)              
           
    ----------------------------------------------------------------
    -- Test 7: Etat "1000", Bouton poussoir = other V1
    -- Changements:
            port_c_i <= "00001000"; -- Boutons poussoirs = 1000
    -- Horloge:
           sim_cycle(MAX_LOOP_CYCLES);
    -- Etats connus:
           -- reset inactif
           -- Dilswitch 1 = 18
           -- Dilswitch 2 = 52
           -- Boutons poussoirs = 1000
    -- Etats a verifier:
           test_vecteur(port_a_o,"00000000",73); -- Bargraphe 1 == OFF
           test_vecteur(port_b_o,"00000000",74); -- 7Seg == OFF
           test_vecteur(port_c_o,"10000000",75); -- Leds rouges (D4/D3/D2/D1) == ON/OFF/OFF/OFF
           
    ----------------------------------------------------------------
    -- Test 8: Etat "1111", Bouton poussoir = other V2 (pression multiple)
    -- Changements:
            port_c_i <= "00001111"; -- Boutons poussoirs = 1111
    -- Horloge:
           sim_cycle(MAX_LOOP_CYCLES);
    -- Etats connus:
           -- reset inactif
           -- Dilswitch 1 = 18
           -- Dilswitch 2 = 52
           -- Boutons poussoirs = 1111
    -- Etats a verifier:
           test_vecteur(port_a_o,"00000000",76); -- Bargraphe 1 == OFF
           test_vecteur(port_b_o,"00000000",77); -- 7Seg == OFF
           test_vecteur(port_c_o,"11110000",78); -- Leds rouges (D4/D3/D2/D1) == ON/ON/ON/ON
           
           
    ----------------------------------------------------------------
    -- Test 9: Changement a la volee
    -- Changements:
            port_a_i <= "11111111"; -- Dilswitch 1 = 255
            port_c_i <= "00001111"; -- Boutons poussoirs = 1111
    -- Horloge:
           sim_cycle(MAX_LOOP_CYCLES);
    -- Changements 2:
            port_a_i <= "10101010"; -- Dilswitch 1 = 170
            port_b_i <= "11000011"; -- Dilswitch 2 = 195
            port_c_i <= "00000010"; -- Boutons poussoirs = 0010
    -- Horloge:
            sim_cycle(MAX_LOOP_CYCLES);       
    -- Etats connus:
           -- reset inactif
           -- Dilswitch 1 = 170
           -- Dilswitch 2 = 195
           -- Boutons poussoirs = 0010
    -- Etats a verifier:
           test_vecteur(port_a_o,"10101010",79); -- Bargraphe 1 == DS1
           test_vecteur(port_b_o,"00111001",80); -- 7Seg == 'C'
           test_vecteur(port_c_o,"00100010",81); -- Leds rouges (D4/D3/D2/D1) == OFF/OFF/ON/OFF, 7seg2 == ON
           
           
    ----------------------------------------------------------------
    -- Test 10: Reset asynchrone prioritaire
    -- Changements:
            reset_i <= '0'; -- reset actif
    -- Horloge:
           sim_cycle(2); -- tres court delai pour verifier la priorite
    -- Etats connus:
           -- reset actif
           -- Dilswitch 1 = 170
           -- Dilswitch 2 = 195
           -- Boutons poussoirs = 0010
    -- Etats a verifier:
           test_vecteur(port_a_o,"00000000",82); -- Bargraphe 1 == OFF
           test_vecteur(port_b_o,"00000000",83); -- 7Seg == OFF
           test_vecteur(port_c_o,"00000000",84); -- Leds rouges (D4/D3/D2/D1) == OFF/OFF/OFF/OFF
                     
    -- FIXME Tous les cas tests du 7 seg de 0 -> F
    -- TAH FIXED :)))))
                          
	sim_end <= TRUE;
	wait;

END PROCESS;

END;
