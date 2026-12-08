// hw-proj: GENERATE HEADER BEGIN
module irq_router (
    // Interrupt sources: one input per source bit, the bit of an irq_out: port
    input  wire uart0_uart_irq,  // uart0.uart_irq: 0 uart0
    input  wire uart1_uart_irq,  // uart1.uart_irq: 1 uart1
    input  wire spi0_spi_irq,  // spi0.spi_irq: 2 spi0
    input  wire spi1_spi_irq,  // spi1.spi_irq: 3 spi1
    input  wire i2c0_i2c_irq,  // i2c0.i2c_irq: 4 i2c0
    input  wire dma0_dma_irq_0,  // dma0.dma_irq[0]: 5 DMA0_0
    input  wire psme0_irq0,  // psme0.irq0: 6 PSME0_IRQ0
    input  wire psml0_irq0,  // psml0.irq0: 7 PSML0_IRQ0
    input  wire timer0_timer_irq_0,  // timer0.timer_irq[0]: 9 TIMER0_0
    input  wire mlacc0_mlacc_irq,  // mlacc0.mlacc_irq: 11 MLACC0
    input  wire sio0_timer_irq_c0,  // sio0.timer_irq_c0: 12 MTIMECMP_C0
    input  wire sio0_timer_irq_c1,  // sio0.timer_irq_c1: 13 MTIMECMP_C1
    input  wire dma0_dma_irq_1,  // dma0.dma_irq[1]: 14 DMA0_1
    input  wire dma0_dma_irq_2,  // dma0.dma_irq[2]: 15 DMA0_2
    input  wire dma0_dma_irq_3,  // dma0.dma_irq[3]: 16 DMA0_3
    input  wire dma0_dma_irq_4,  // dma0.dma_irq[4]: 17 DMA0_4
    input  wire dma0_dma_irq_5,  // dma0.dma_irq[5]: 18 DMA0_5
    input  wire dma0_dma_irq_6,  // dma0.dma_irq[6]: 19 DMA0_6
    input  wire dma0_dma_irq_7,  // dma0.dma_irq[7]: 20 DMA0_7
    input  wire sio0_fifo_irq_c0,  // sio0.fifo_irq_c0: 21 SIO_FIFO_C0
    input  wire sio0_fifo_irq_c1,  // sio0.fifo_irq_c1: 22 SIO_FIFO_C1
    input  wire gpio0_pad_irq_0,  // gpio0.pad_irq[0]: 26 GPIO0
    input  wire gpio0_pad_irq_1,  // gpio0.pad_irq[1]: 27 GPIO1
    input  wire gpio0_pad_irq_2,  // gpio0.pad_irq[2]: 28 GPIO2
    input  wire gpio0_pad_irq_3,  // gpio0.pad_irq[3]: 29 GPIO3
    input  wire gpio0_pad_irq_4,  // gpio0.pad_irq[4]: 30 GPIO4
    input  wire gpio0_pad_irq_5,  // gpio0.pad_irq[5]: 31 GPIO5
    input  wire gpio0_pad_irq_6,  // gpio0.pad_irq[6]: 32 GPIO6
    input  wire gpio0_pad_irq_7,  // gpio0.pad_irq[7]: 33 GPIO7
    input  wire gpio0_pad_irq_8,  // gpio0.pad_irq[8]: 34 GPIO8
    input  wire gpio0_pad_irq_9,  // gpio0.pad_irq[9]: 35 GPIO9
    input  wire gpio0_pad_irq_10,  // gpio0.pad_irq[10]: 36 GPIO10
    input  wire gpio0_pad_irq_11,  // gpio0.pad_irq[11]: 37 GPIO11
    input  wire gpio0_pad_irq_12,  // gpio0.pad_irq[12]: 38 GPIO12
    input  wire gpio0_pad_irq_13,  // gpio0.pad_irq[13]: 39 GPIO13
    input  wire gpio0_pad_irq_14,  // gpio0.pad_irq[14]: 40 GPIO14
    input  wire gpio0_pad_irq_19,  // gpio0.pad_irq[19]: 41 GPIO19
    input  wire gpio0_pad_irq_20,  // gpio0.pad_irq[20]: 42 GPIO20
    input  wire gpio0_pad_irq_21,  // gpio0.pad_irq[21]: 43 GPIO21
    input  wire gpio0_pad_irq_22,  // gpio0.pad_irq[22]: 44 GPIO22
    input  wire gpio0_pad_irq_23,  // gpio0.pad_irq[23]: 45 GPIO23
    input  wire gpio0_pad_irq_24,  // gpio0.pad_irq[24]: 46 GPIO24
    input  wire gpio0_pad_irq_25,  // gpio0.pad_irq[25]: 47 GPIO25
    input  wire gpio0_pad_irq_26,  // gpio0.pad_irq[26]: 48 GPIO26
    input  wire gpio0_pad_irq_27,  // gpio0.pad_irq[27]: 49 GPIO27
    input  wire gpio0_pad_irq_28,  // gpio0.pad_irq[28]: 50 GPIO28
    input  wire gpio0_pad_irq_29,  // gpio0.pad_irq[29]: 51 GPIO29
    input  wire gpio0_pad_irq_30,  // gpio0.pad_irq[30]: 52 GPIO30
    input  wire gpio0_pad_irq_31,  // gpio0.pad_irq[31]: 53 GPIO31
    input  wire gpio0_pad_irq_32,  // gpio0.pad_irq[32]: 54 GPIO32
    input  wire gpio0_pad_irq_33,  // gpio0.pad_irq[33]: 55 GPIO33
    input  wire gpio0_pad_irq_34,  // gpio0.pad_irq[34]: 56 GPIO34
    input  wire gpio0_pad_irq_35,  // gpio0.pad_irq[35]: 57 GPIO35
    input  wire gpio0_pad_irq_36,  // gpio0.pad_irq[36]: 58 GPIO36
    input  wire gpio0_pad_irq_37,  // gpio0.pad_irq[37]: 59 GPIO37
    input  wire gpio0_pad_irq_43,  // gpio0.pad_irq[43]: 60 GPIO43
    input  wire timer0_timer_irq_1,  // timer0.timer_irq[1]: 61 TIMER0_1
    input  wire timer0_timer_irq_2,  // timer0.timer_irq[2]: 62 TIMER0_2
    input  wire timer0_timer_irq_3,  // timer0.timer_irq[3]: 63 TIMER0_3
    input  wire timer0_timer_irq_4,  // timer0.timer_irq[4]: 64 TIMER0_CAP0
    input  wire timer0_timer_irq_5,  // timer0.timer_irq[5]: 65 TIMER0_CAP1
    input  wire timer0_timer_irq_6,  // timer0.timer_irq[6]: 66 TIMER0_CAP2
    input  wire timer0_timer_irq_7,  // timer0.timer_irq[7]: 67 TIMER0_CAP3
    input  wire watchdog0_wdog_irq,  // watchdog0.wdog_irq: 68 watchdog0
    input  wire rcc0_lost_clk_0,  // rcc0.lost_clk[0]: 69 CLK_LOST_PIN
    input  wire rcc0_lost_clk_1,  // rcc0.lost_clk[1]: 70 CLK_LOST_ROSC
    input  wire rcc0_meas_done,  // rcc0.meas_done: 71 CLK_MEAS_DONE
    input  wire adc0_adc_irq_0,  // adc0.adc_irq[0]: 72 ADC0_READY
    input  wire adc0_adc_irq_1,  // adc0.adc_irq[1]: 73 ADC0_OVERRUN
    input  wire adc0_adc_irq_2,  // adc0.adc_irq[2]: 74 ADC0_TIMEOUT
    input  wire psme0_irq1,  // psme0.irq1: 75 PSME0_IRQ1
    input  wire psml0_irq1,  // psml0.irq1: 76 PSML0_IRQ1
    input  wire psmshr0_shr_irq,  // psmshr0.shr_irq: 78 PSMSHR0
    input  wire rcc0_ready_clk_0,  // rcc0.ready_clk[0]: 79 CLK_READY_PIN
    input  wire rcc0_ready_clk_1,  // rcc0.ready_clk[1]: 80 CLK_READY_ROSC

    // Interrupt vectors of the cores: bit N is the line with number N, 0 where there is none
    output wire [80:0] core0_irq,  // core0.irq
    output wire [80:0] core1_irq  // core1.irq
);
// hw-proj: GENERATE HEADER END

    // hw-proj: GENERATE BEGIN

    // The interrupt vector of each core: the OR of the sources of the line that has the bit's number
    // core0.irq
    assign core0_irq[0] = uart0_uart_irq;  // 0 uart0
    assign core0_irq[1] = uart1_uart_irq;  // 1 uart1
    assign core0_irq[2] = spi0_spi_irq;  // 2 spi0
    assign core0_irq[3] = spi1_spi_irq;  // 3 spi1
    assign core0_irq[4] = i2c0_i2c_irq;  // 4 i2c0
    assign core0_irq[5] = dma0_dma_irq_0;  // 5 DMA0_0
    assign core0_irq[6] = psme0_irq0;  // 6 PSME0_IRQ0
    assign core0_irq[7] = psml0_irq0;  // 7 PSML0_IRQ0
    assign core0_irq[8] = 1'h0;
    assign core0_irq[9] = timer0_timer_irq_0;  // 9 TIMER0_0
    assign core0_irq[10] = 1'h0;
    assign core0_irq[11] = mlacc0_mlacc_irq;  // 11 MLACC0
    assign core0_irq[12] = sio0_timer_irq_c0;  // 12 MTIMECMP_C0
    assign core0_irq[13] = sio0_timer_irq_c1;  // 13 MTIMECMP_C1
    assign core0_irq[14] = dma0_dma_irq_1;  // 14 DMA0_1
    assign core0_irq[15] = dma0_dma_irq_2;  // 15 DMA0_2
    assign core0_irq[16] = dma0_dma_irq_3;  // 16 DMA0_3
    assign core0_irq[17] = dma0_dma_irq_4;  // 17 DMA0_4
    assign core0_irq[18] = dma0_dma_irq_5;  // 18 DMA0_5
    assign core0_irq[19] = dma0_dma_irq_6;  // 19 DMA0_6
    assign core0_irq[20] = dma0_dma_irq_7;  // 20 DMA0_7
    assign core0_irq[21] = sio0_fifo_irq_c0;  // 21 SIO_FIFO_C0
    assign core0_irq[22] = sio0_fifo_irq_c1;  // 22 SIO_FIFO_C1
    assign core0_irq[25:23] = 3'h0;
    assign core0_irq[26] = gpio0_pad_irq_0;  // 26 GPIO0
    assign core0_irq[27] = gpio0_pad_irq_1;  // 27 GPIO1
    assign core0_irq[28] = gpio0_pad_irq_2;  // 28 GPIO2
    assign core0_irq[29] = gpio0_pad_irq_3;  // 29 GPIO3
    assign core0_irq[30] = gpio0_pad_irq_4;  // 30 GPIO4
    assign core0_irq[31] = gpio0_pad_irq_5;  // 31 GPIO5
    assign core0_irq[32] = gpio0_pad_irq_6;  // 32 GPIO6
    assign core0_irq[33] = gpio0_pad_irq_7;  // 33 GPIO7
    assign core0_irq[34] = gpio0_pad_irq_8;  // 34 GPIO8
    assign core0_irq[35] = gpio0_pad_irq_9;  // 35 GPIO9
    assign core0_irq[36] = gpio0_pad_irq_10;  // 36 GPIO10
    assign core0_irq[37] = gpio0_pad_irq_11;  // 37 GPIO11
    assign core0_irq[38] = gpio0_pad_irq_12;  // 38 GPIO12
    assign core0_irq[39] = gpio0_pad_irq_13;  // 39 GPIO13
    assign core0_irq[40] = gpio0_pad_irq_14;  // 40 GPIO14
    assign core0_irq[41] = gpio0_pad_irq_19;  // 41 GPIO19
    assign core0_irq[42] = gpio0_pad_irq_20;  // 42 GPIO20
    assign core0_irq[43] = gpio0_pad_irq_21;  // 43 GPIO21
    assign core0_irq[44] = gpio0_pad_irq_22;  // 44 GPIO22
    assign core0_irq[45] = gpio0_pad_irq_23;  // 45 GPIO23
    assign core0_irq[46] = gpio0_pad_irq_24;  // 46 GPIO24
    assign core0_irq[47] = gpio0_pad_irq_25;  // 47 GPIO25
    assign core0_irq[48] = gpio0_pad_irq_26;  // 48 GPIO26
    assign core0_irq[49] = gpio0_pad_irq_27;  // 49 GPIO27
    assign core0_irq[50] = gpio0_pad_irq_28;  // 50 GPIO28
    assign core0_irq[51] = gpio0_pad_irq_29;  // 51 GPIO29
    assign core0_irq[52] = gpio0_pad_irq_30;  // 52 GPIO30
    assign core0_irq[53] = gpio0_pad_irq_31;  // 53 GPIO31
    assign core0_irq[54] = gpio0_pad_irq_32;  // 54 GPIO32
    assign core0_irq[55] = gpio0_pad_irq_33;  // 55 GPIO33
    assign core0_irq[56] = gpio0_pad_irq_34;  // 56 GPIO34
    assign core0_irq[57] = gpio0_pad_irq_35;  // 57 GPIO35
    assign core0_irq[58] = gpio0_pad_irq_36;  // 58 GPIO36
    assign core0_irq[59] = gpio0_pad_irq_37;  // 59 GPIO37
    assign core0_irq[60] = gpio0_pad_irq_43;  // 60 GPIO43
    assign core0_irq[61] = timer0_timer_irq_1;  // 61 TIMER0_1
    assign core0_irq[62] = timer0_timer_irq_2;  // 62 TIMER0_2
    assign core0_irq[63] = timer0_timer_irq_3;  // 63 TIMER0_3
    assign core0_irq[64] = timer0_timer_irq_4;  // 64 TIMER0_CAP0
    assign core0_irq[65] = timer0_timer_irq_5;  // 65 TIMER0_CAP1
    assign core0_irq[66] = timer0_timer_irq_6;  // 66 TIMER0_CAP2
    assign core0_irq[67] = timer0_timer_irq_7;  // 67 TIMER0_CAP3
    assign core0_irq[68] = watchdog0_wdog_irq;  // 68 watchdog0
    assign core0_irq[69] = rcc0_lost_clk_0;  // 69 CLK_LOST_PIN
    assign core0_irq[70] = rcc0_lost_clk_1;  // 70 CLK_LOST_ROSC
    assign core0_irq[71] = rcc0_meas_done;  // 71 CLK_MEAS_DONE
    assign core0_irq[72] = adc0_adc_irq_0;  // 72 ADC0_READY
    assign core0_irq[73] = adc0_adc_irq_1;  // 73 ADC0_OVERRUN
    assign core0_irq[74] = adc0_adc_irq_2;  // 74 ADC0_TIMEOUT
    assign core0_irq[75] = psme0_irq1;  // 75 PSME0_IRQ1
    assign core0_irq[76] = psml0_irq1;  // 76 PSML0_IRQ1
    assign core0_irq[77] = 1'h0;
    assign core0_irq[78] = psmshr0_shr_irq;  // 78 PSMSHR0
    assign core0_irq[79] = rcc0_ready_clk_0;  // 79 CLK_READY_PIN
    assign core0_irq[80] = rcc0_ready_clk_1;  // 80 CLK_READY_ROSC
    // core1.irq
    assign core1_irq[0] = uart0_uart_irq;  // 0 uart0
    assign core1_irq[1] = uart1_uart_irq;  // 1 uart1
    assign core1_irq[2] = spi0_spi_irq;  // 2 spi0
    assign core1_irq[3] = spi1_spi_irq;  // 3 spi1
    assign core1_irq[4] = i2c0_i2c_irq;  // 4 i2c0
    assign core1_irq[5] = dma0_dma_irq_0;  // 5 DMA0_0
    assign core1_irq[6] = psme0_irq0;  // 6 PSME0_IRQ0
    assign core1_irq[7] = psml0_irq0;  // 7 PSML0_IRQ0
    assign core1_irq[8] = 1'h0;
    assign core1_irq[9] = timer0_timer_irq_0;  // 9 TIMER0_0
    assign core1_irq[10] = 1'h0;
    assign core1_irq[11] = mlacc0_mlacc_irq;  // 11 MLACC0
    assign core1_irq[12] = sio0_timer_irq_c0;  // 12 MTIMECMP_C0
    assign core1_irq[13] = sio0_timer_irq_c1;  // 13 MTIMECMP_C1
    assign core1_irq[14] = dma0_dma_irq_1;  // 14 DMA0_1
    assign core1_irq[15] = dma0_dma_irq_2;  // 15 DMA0_2
    assign core1_irq[16] = dma0_dma_irq_3;  // 16 DMA0_3
    assign core1_irq[17] = dma0_dma_irq_4;  // 17 DMA0_4
    assign core1_irq[18] = dma0_dma_irq_5;  // 18 DMA0_5
    assign core1_irq[19] = dma0_dma_irq_6;  // 19 DMA0_6
    assign core1_irq[20] = dma0_dma_irq_7;  // 20 DMA0_7
    assign core1_irq[21] = sio0_fifo_irq_c0;  // 21 SIO_FIFO_C0
    assign core1_irq[22] = sio0_fifo_irq_c1;  // 22 SIO_FIFO_C1
    assign core1_irq[25:23] = 3'h0;
    assign core1_irq[26] = gpio0_pad_irq_0;  // 26 GPIO0
    assign core1_irq[27] = gpio0_pad_irq_1;  // 27 GPIO1
    assign core1_irq[28] = gpio0_pad_irq_2;  // 28 GPIO2
    assign core1_irq[29] = gpio0_pad_irq_3;  // 29 GPIO3
    assign core1_irq[30] = gpio0_pad_irq_4;  // 30 GPIO4
    assign core1_irq[31] = gpio0_pad_irq_5;  // 31 GPIO5
    assign core1_irq[32] = gpio0_pad_irq_6;  // 32 GPIO6
    assign core1_irq[33] = gpio0_pad_irq_7;  // 33 GPIO7
    assign core1_irq[34] = gpio0_pad_irq_8;  // 34 GPIO8
    assign core1_irq[35] = gpio0_pad_irq_9;  // 35 GPIO9
    assign core1_irq[36] = gpio0_pad_irq_10;  // 36 GPIO10
    assign core1_irq[37] = gpio0_pad_irq_11;  // 37 GPIO11
    assign core1_irq[38] = gpio0_pad_irq_12;  // 38 GPIO12
    assign core1_irq[39] = gpio0_pad_irq_13;  // 39 GPIO13
    assign core1_irq[40] = gpio0_pad_irq_14;  // 40 GPIO14
    assign core1_irq[41] = gpio0_pad_irq_19;  // 41 GPIO19
    assign core1_irq[42] = gpio0_pad_irq_20;  // 42 GPIO20
    assign core1_irq[43] = gpio0_pad_irq_21;  // 43 GPIO21
    assign core1_irq[44] = gpio0_pad_irq_22;  // 44 GPIO22
    assign core1_irq[45] = gpio0_pad_irq_23;  // 45 GPIO23
    assign core1_irq[46] = gpio0_pad_irq_24;  // 46 GPIO24
    assign core1_irq[47] = gpio0_pad_irq_25;  // 47 GPIO25
    assign core1_irq[48] = gpio0_pad_irq_26;  // 48 GPIO26
    assign core1_irq[49] = gpio0_pad_irq_27;  // 49 GPIO27
    assign core1_irq[50] = gpio0_pad_irq_28;  // 50 GPIO28
    assign core1_irq[51] = gpio0_pad_irq_29;  // 51 GPIO29
    assign core1_irq[52] = gpio0_pad_irq_30;  // 52 GPIO30
    assign core1_irq[53] = gpio0_pad_irq_31;  // 53 GPIO31
    assign core1_irq[54] = gpio0_pad_irq_32;  // 54 GPIO32
    assign core1_irq[55] = gpio0_pad_irq_33;  // 55 GPIO33
    assign core1_irq[56] = gpio0_pad_irq_34;  // 56 GPIO34
    assign core1_irq[57] = gpio0_pad_irq_35;  // 57 GPIO35
    assign core1_irq[58] = gpio0_pad_irq_36;  // 58 GPIO36
    assign core1_irq[59] = gpio0_pad_irq_37;  // 59 GPIO37
    assign core1_irq[60] = gpio0_pad_irq_43;  // 60 GPIO43
    assign core1_irq[61] = timer0_timer_irq_1;  // 61 TIMER0_1
    assign core1_irq[62] = timer0_timer_irq_2;  // 62 TIMER0_2
    assign core1_irq[63] = timer0_timer_irq_3;  // 63 TIMER0_3
    assign core1_irq[64] = timer0_timer_irq_4;  // 64 TIMER0_CAP0
    assign core1_irq[65] = timer0_timer_irq_5;  // 65 TIMER0_CAP1
    assign core1_irq[66] = timer0_timer_irq_6;  // 66 TIMER0_CAP2
    assign core1_irq[67] = timer0_timer_irq_7;  // 67 TIMER0_CAP3
    assign core1_irq[68] = watchdog0_wdog_irq;  // 68 watchdog0
    assign core1_irq[69] = rcc0_lost_clk_0;  // 69 CLK_LOST_PIN
    assign core1_irq[70] = rcc0_lost_clk_1;  // 70 CLK_LOST_ROSC
    assign core1_irq[71] = rcc0_meas_done;  // 71 CLK_MEAS_DONE
    assign core1_irq[72] = adc0_adc_irq_0;  // 72 ADC0_READY
    assign core1_irq[73] = adc0_adc_irq_1;  // 73 ADC0_OVERRUN
    assign core1_irq[74] = adc0_adc_irq_2;  // 74 ADC0_TIMEOUT
    assign core1_irq[75] = psme0_irq1;  // 75 PSME0_IRQ1
    assign core1_irq[76] = psml0_irq1;  // 76 PSML0_IRQ1
    assign core1_irq[77] = 1'h0;
    assign core1_irq[78] = psmshr0_shr_irq;  // 78 PSMSHR0
    assign core1_irq[79] = rcc0_ready_clk_0;  // 79 CLK_READY_PIN
    assign core1_irq[80] = rcc0_ready_clk_1;  // 80 CLK_READY_ROSC

    // hw-proj: GENERATE END

endmodule
