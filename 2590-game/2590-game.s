# LINK TO TEAM VIDEO
# https://media.heanet.ie/page/437443743152413c99178cee57e5cd5c

  .syntax unified          @ Use unified syntax for all ARM processors
  .cpu cortex-m4           @ Specify CPU is Cortex-M4
  .fpu softvfp             @ Use software floating point operations
  .thumb                   @ Use Thumb instruction set for code density
  
  .global Main             @ Make Main function visible to linker
  .global SysTick_Handler  @ Make SysTick_Handler visible to linker
  .global EXTI0_IRQHandler @ Make EXTI0_IRQHandler visible to linker

  @ Definitions are in definitions.s to keep this file "clean"
  .include "definitions.s" @ Include definitions file containing constants

  .equ    BLINK_PERIOD, 250  @ Define constant for LED blink period (250ms)
  .equ RANDOM_SEED, 0x20009ac7 @ Define address for random seed variable
  .equ LIGHT_NUMBER, 0x20009aca @ Define address for light number variable

  .section .text           @ Start of code section

Main:            
  PUSH  {R4-R5,LR}         @ Save registers R4, R5 and link register


  @
  @ Prepare GPIO Port E Pin 9 for output (LED LD3)
  @ We'll blink LED LD3 (the orange LED)
  @

  @ Enable GPIO port E by enabling its clock
  LDR     R4, =RCC_AHBENR   @ Load address of AHB peripheral clock register
  LDR     R5, [R4]          @ Read current register value
  ORR     R5, R5, #(0b1 << (RCC_AHBENR_GPIOEEN_BIT)) @ Set GPIOE enable bit
  STR     R5, [R4]          @ Store updated register value

  @ Configure all LED pins (pins 8 to 15) for output using one mask.
  @ Clear bits for pins 8-15 and then set them to "01" (output mode).
  LDR     R0, =GPIOE_MODER  @ Load address of GPIOE mode register
  LDR     R1, [R0]          @ Read current register value
  LDR     R2, =0xFFFF0000   @ Load mask to clear bits for pins 8-15
  BIC     R1, R1, R2        @ Clear mode bits for pins 8-15
  LDR     R2, =0x55550000   @ Load pattern for setting pins to output mode
  ORR     R1, R1, R2        @ Set mode "01" for each pin (output mode)
  STR     R1, [R0]          @ Store updated register value

  @ Initialise the first countdown
  LDR     R4, =blink_countdown @ Load address of blink countdown variable
  LDR     R5, =BLINK_PERIOD    @ Load blink period value
  STR     R5, [R4]             @ Initialize countdown with blink period

  @ Configure SysTick Timer to generate an interrupt every 1ms
  LDR     R4, =SCB_ICSR        @ Load SCB interrupt control register address
  LDR     R5, =SCB_ICSR_PENDSTCLR @ Load value to clear pending SysTick
  STR     R5, [R4]             @ Clear any pending SysTick interrupts

  LDR     R4, =SYSTICK_CSR     @ Load SysTick control register address
  LDR     R5, =0               @ Load value to disable SysTick
  STR     R5, [R4]             @ Stop SysTick timer
  
  LDR     R4, =SYSTICK_LOAD    @ Load SysTick reload value register
  LDR     R5, =7999            @ Load value for 1ms (8MHz clock / 1000Hz - 1)
  STR     R5, [R4]             @ Set reload value for 1ms interrupts

  LDR     R4, =SYSTICK_VAL     @ Load SysTick current value register
  LDR     R5, =0x1             @ Load any value to clear current counter
  STR     R5, [R4]             @ Reset SysTick counter to 0

  LDR     R4, =SYSTICK_CSR     @ Load SysTick control register address
  LDR     R5, =0x7             @ Enable SysTick, enable interrupts, use CPU clock
  STR     R5, [R4]             @ Start SysTick timer


  @
  @ Prepare external interrupt Line 0 (USER pushbutton)
  @ We'll count the number of times the button is pressed
  @

  @ Configure USER pushbutton (GPIO Port A Pin 0 on STM32F3 Discovery
  @   kit) to use the EXTI0 external interrupt signal
  @ Determined by bits 3..0 of the External Interrrupt Control
  @   Register (EXTIICR)
  LDR     R4, =SYSCFG_EXTIICR1 @ Load external interrupt config register
  LDR     R5, [R4]             @ Read current register value
  BIC     R5, R5, #0b1111      @ Clear bits 3-0 to select port A for EXTI0
  STR     R5, [R4]             @ Store updated register value

  @ Enable (unmask) interrupts on external interrupt Line0
  LDR     R4, =EXTI_IMR        @ Load interrupt mask register address
  LDR     R5, [R4]             @ Read current register value
  ORR     R5, R5, #1           @ Set bit 0 to enable EXTI0 interrupts
  STR     R5, [R4]             @ Store updated register value

  @ Set falling edge detection on Line0
  LDR     R4, =EXTI_FTSR       @ Load falling trigger selection register
  LDR     R5, [R4]             @ Read current register value
  ORR     R5, R5, #1           @ Set bit 0 to trigger on falling edge
  STR     R5, [R4]             @ Store updated register value

  @ Enable NVIC interrupt #6 (external interrupt Line0)
  LDR     R4, =NVIC_ISER       @ Load NVIC interrupt set enable register
  MOV     R5, #(1<<6)          @ Set bit 6 for EXTI0 interrupt
  STR     R5, [R4]             @ Enable EXTI0 interrupt in NVIC

  @ Nothing else to do in Main
  @ Idle loop forever (welcome to interrupts!!)
Idle_Loop:                     @ Main idle loop

  BL initialSpin               @ Call initialSpin function 

  LDR R5, =3000                @ Load delay value (3000ms)
delayBeforeSpin:               @ Loop label for delay before spin
  BL Systick_Timer             @ Call 1ms delay function
  ADD R6, R6, #1               @ Increment counter
  CMP R6, R5                   @ Compare counter with delay value
  BNE delayBeforeSpin          @ Loop if not reached delay value

  LDR R5, =LIGHT_NUMBER        @ Load address of LIGHT_NUMBER variable
  STRH R0, [R5]                @ Store current light position from R0

  LDR   R4, =RANDOM_SEED       @ Load address of RANDOM_SEED
  LDRB  R1, [R4]               @ Load random seed into R1
  BL    rouletteSpinner        @ Call rouletteSpinner with seed in R1

  LDR R5, =1000                @ Load delay value (1000ms)
  MOV R6, #0                   @ Initialize counter
  
delayBeforeResult:             @ Loop label for delay before showing result
  ADD R6, R6, #1               @ Increment counter
  BL Systick_Timer             @ Call 1ms delay function
  CMP R6, R5                   @ Compare counter with delay value
  BNE delayBeforeResult        @ Loop if not reached delay value

  LDR R5, =LIGHT_NUMBER        @ Load address of LIGHT_NUMBER variable
  LDRH R1, [R5]                @ Load stored light position

  CMP R1, R0                   @ Compare stored position with current position
  BNE incorrect                @ Branch if not equal (incorrect)

  LDR R4, =GPIOE_ODR           @ Load GPIOE output data register address
  LDR R5, [R4]                 @ Read current register value
  EOR R5, #(0b1<<(LD7_PIN))    @ Toggle LED7 (green LED) for correct match
  STR R5, [R4]                 @ Write updated register value
  B End_Main                   @ Branch to end of main

incorrect:                     @ Label for incorrect match

  LDR R4, =GPIOE_ODR           @ Load GPIOE output data register address
  LDR R5, [R4]                 @ Read current register value
  EOR R5, #(0b1<<(LD3_PIN))    @ Toggle LED3 (orange LED) for incorrect match
  STR R5, [R4]                 @ Write updated register value

  B End_Main                   @ Branch to end of main

End_Main:                      @ End of main function
  POP   {R4-R5,PC}             @ Restore registers and return


@
@ SysTick interrupt handler 
@
  .type  SysTick_Handler, %function @ Define SysTick_Handler as a function
SysTick_Handler:                    @ SysTick interrupt handler
    PUSH {R4, R5, LR}               @ Save registers
    @ Update RANDOM_SEED counter (cycles 0 to 16)

    LDR   R4, =RANDOM_SEED          @ Load address of RANDOM_SEED
    LDRB   R0, [R4]                 @ Get current seed value as byte
    ADD   R0, R0, #1                @ Increment seed value
    
    LDR R5, =1500                   @ Load upper limit for seed
    CMP   R0, R5                    @ Compare with upper limit
    BLT   store_seed                @ If less than limit, store value
    MOV   R0, #500                  @ Reset to 500 if over limit
               
store_seed:                         @ Label for storing seed value
    STRB   R0, [R4]                 @ Store updated value back as byte

   
    @ Acknowledge the SysTick interrupt
    LDR   R4, =SCB_ICSR             @ Load interrupt control register address
    LDR   R5, =SCB_ICSR_PENDSTCLR   @ Load bit pattern to clear pending SysTick
    STR   R5, [R4]                  @ Clear the SysTick interrupt


    POP   {R4, R5, PC}              @ Restore registers and return



@
@ External interrupt line 0 interrupt handler
@   (count button presses)
@
  .type  EXTI0_IRQHandler, %function @ Define EXTI0_IRQHandler as a function
EXTI0_IRQHandler:                    @ Button press interrupt handler

  PUSH  {R4-R6, LR}            @ Save registers

  LDR   R4, =EXTI_PR                @ Load address of pending register
  MOV   R5, #(1<<0)                 @ Set bit 0 pattern
  STR   R5, [R4]                    @ Clear the pending interrupt

  EOR R1, #0x1                      @ Toggle R1 (0/1) to track button state
   

  @ Return from interrupt handler
  POP  {R4-R6, PC}             @ Restore registers and return
  
@ Pseudo-code for initialSpin:
@ int initialSpin(boolean buttonPressed) {
@     int ledMask = (1 << 8);
@     while(!buttonPressed) {
@         setGPIOE_ODR(ledMask);
@         int delayCounter = 0;
@         while(delayCounter < 1000) { 
@             systickTimer(); delayCounter++;
@         }
@         if(buttonPressed) break;
@         ledMask = ledMask << 1;
@         if(ledMask >= (1 << 16)) { ledMask = (1 << 8); }
@     }
@     return ledMask;
@ }
@
@ initialSpin subroutine
@ This function spins the LEDs in a circle until a user button press interrupts the spin.
@ It returns the LED mask corresponding to the LED that was on when the button was pressed.
@
@ Parameters:
@   R1: Button state (0 for not pressed, 1 for pressed)
@ Return:
@   R0: LED mask (returned value)
@
initialSpin:                         @ Function to initialize spinning pattern

    PUSH {R4-R7, LR}       @ Save registers
    MOV   R7, #(1 << 8)             @ Start with LED at pin 8 (mask)
.Lspin:                             @ Spin loop label
    LDR   R4, =GPIOE_ODR            @ Load output data register address
    MOV   R5, R7                    @ Move current LED mask to R5
    STR   R5, [R4]                  @ Turn on current LED only
    MOV   R6, #0                    @ Initialize delay counter
.LsecondDelay:                      @ Delay loop label
    ADD   R6, R6, #1                @ Increment delay counter
    BL    Systick_Timer             @ Call 1ms delay function
    CMP R1, #1                      @ Check if button was pressed (R1=1)
    BEQ .LendInitialSpin            @ If pressed, end the spinning
    CMP   R6, #1000                 @ Check if delay reached 1000ms
    BNE   .LsecondDelay             @ If not, continue delay loop
    LSL   R7, R7, #1                @ Shift to next LED
    CMP   R7, #(1 << 16)            @ Check if past last LED (pin 15)
    BCS   .LresetMask               @ If so, reset to first LED
    B     .Lspin                    @ Continue spinning
.LresetMask:                        @ Reset mask label

    MOV   R7, #(1 << 8)             @ Reset to first LED (pin 8)
    B     .Lspin                    @ Continue spinning

.LendInitialSpin:                   @ End of initial spin
   
    MOV R0, R7                      @ Save final LED position to R0

    POP   {R4-R7, PC}      @ Restore registers and return



@ Pseudo-code for Systick_Timer:
@ void systickTimer() {
@     int iterations = 1;
@     while(iterations > 0) {
@         while((SYSTICK_CSR & (1 << 16)) == 0) { /* busy-wait */ }
@         iterations--;
@     }
@ }
@
@ Systick_Timer subroutine
@
Systick_Timer:                      @ Function for precise 1ms delay
    PUSH {R4-R6, LR}           @ Save registers
    MOV  R6, #1                     @ Set iterations for 1ms delay
.L_delay_loop:                      @ Delay loop label
.L_wait:                            @ Wait loop label
    LDR  R4, =SYSTICK_CSR           @ Load control/status register address
    LDR  R5, [R4]                   @ Read current register value
    AND  R5, R5, #(1 << 16)         @ Extract COUNTFLAG bit
    CMP  R5, #0                     @ Check if flag is set
    BEQ  .L_wait                    @ If not set, keep waiting
    SUBS R6, R6, #1                 @ Decrement iteration counter
    CMP  R6, #0                     @ Check if all iterations done
    BNE  .L_delay_loop              @ If not, repeat delay loop

    POP  {R4-R6, PC}           @ Restore registers and return

@ Pseudo-code for rouletteSpinner:
@ int rouletteSpinner(int seed) {
@     int delaySpeed = 2;
@     int ledMask = (1 << 8);
@     while(delaySpeed <= seed) {
@         setGPIOE_ODR(ledMask);
@         int counter = 0;
@         while(counter < delaySpeed) {
@             systickTimer(); counter += 2;
@         }
@         delaySpeed += 2;
@         if(delaySpeed > seed) break;
@         ledMask = ledMask << 1;
@         if(ledMask >= (1 << 16)) { ledMask = (1 << 8); }
@     }
@     int finalDelay = 3000, counter = 0;
@     while(counter < finalDelay) { systickTimer(); counter++; }
@     toggleGPIOE_LED(ledMask);
@     return ledMask;
@ }
@
@ rouletteSpinner subroutine
@
@ This function animates the roulette-style LED spinner. It cycles through the LEDs,
@ gradually increasing the delay until a random seed threshold is reached, then stops.
@ It returns the final LED mask (position) in R0.
@
@ Parameters:
@   R1: Seed parameter
@ Return:
@   R0: LED mask corresponding to the LED that stopped the spin.
@
rouletteSpinner:                    @ Function for roulette spin animation

    PUSH {R4-R9, LR}       @ Save registers
    LDR R8, =2                      @ Initialize spin speed (delay)

    MOV   R7, #(1 << 8)             @ Start with LED at pin 8
.LspinRoulette:                     @ Roulette spin loop
    LDR   R4, =GPIOE_ODR            @ Load output data register address
    MOV   R5, R7                    @ Move current LED mask to R5
    STR   R5, [R4]                  @ Turn on current LED only
    
    MOV   R6, #0                    @ Initialize delay counter
.LdelayRoulette:                    @ Roulette delay loop
    ADD   R6, R6, #2                @ Increment counter by 2
    BL    Systick_Timer             @ Call 1ms delay
    CMP   R6, R8                    @ Check if delay reached
    BNE   .LdelayRoulette           @ If not, continue delay

    ADD R8, R8, #2                  @ Increase delay (slow down spin)
    CMP R8, R1                     @ Compare with seed parameter
    BGT .LendRoulette               @ If greater, end roulette spin

    LSL   R7, R7, #1                @ Shift to next LED
    CMP   R7, #(1 << 16)            @ Check if past last LED
    BCS   .LresetMaskRoulette       @ If so, reset to first LED
    B     .LspinRoulette            @ Continue spinning
.LresetMaskRoulette:                @ Reset mask label

    MOV   R7, #(1 << 8)             @ Reset to first LED (pin 8)
    B     .LspinRoulette            @ Continue spinning

.LendRoulette:                      @ End of roulette spin

    LDR R6, =3000                   @ Set final delay value (3000ms)
    MOV R5, #0                      @ Initialize counter
.LdelayBeforeEnd:                   @ Final delay loop
    ADD R5, R5, #1                  @ Increment counter
    BL Systick_Timer                @ Call 1ms delay
    CMP R5, R6                      @ Check if delay reached
    BNE .LdelayBeforeEnd            @ If not, continue delay
  
    LDR R4, =GPIOE_ODR              @ Load output data register address
    LDR R5, [R4]                    @ Read current value
    EOR R5, R5, R7                  @ Toggle final LED position
    STR R5, [R4]                    @ Update register value

    MOV R0, R7                      @ Save final LED position to R0

    POP {R4-R9, PC}        @ Restore registers and return

  .section .data                    @ Start of data section
  
button_count:                       @ Variable to store button press count
  .space  4                         @ Allocate 4 bytes

blink_countdown:                    @ Variable to store blink countdown
  .space  4                         @ Allocate 4 bytes

  .end                              @ End of assembly file
