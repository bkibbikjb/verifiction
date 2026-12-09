`include "param_def.v"

package mcdf_pkg;

  import chnl_pkg::*;
  import reg_pkg::*;
  import arb_pkg::*;
  import fmt_pkg::*;
  import rpt_pkg::*;

  typedef struct packed {
    bit[2:0] len;
    bit[1:0] prio;
    bit en; 
    bit[7:0] avail;  // the margin of the fifo
  } mcdf_reg_t;

  typedef enum {RW_LEN, RW_PRIO, RW_EN, RD_AVAIL} mcdf_field_t;

  // Reference Model, software model to predict expected MCDF outputs.
  class mcdf_refmod;
    local virtual mcdf_intf intf;
    local string name;
    mcdf_reg_t regs[3];
    mailbox #(reg_trans) reg_mb;
    mailbox #(mon_data_t) in_mbs[3];
    mailbox #(fmt_trans) out_mbs[3];

    function new(string name="mcdf_refmod");
      this.name = name;
      foreach(this.out_mbs[i]) this.out_mbs[i] = new();
    endfunction

    task run();
      fork
        do_reset();
        this.do_reg_update();
        do_packet(0);
        do_packet(1);
        do_packet(2);
      join
    endtask

    task do_reg_update();
      reg_trans t;
      forever begin
        this.reg_mb.get(t);
        if(t.addr[7:4] == 0 && t.cmd == `WRITE) begin
          this.regs[t.addr[3:2]].en = t.data[0];
          this.regs[t.addr[3:2]].prio = t.data[2:1];
          this.regs[t.addr[3:2]].len = t.data[5:3];
        end
        else if(t.addr[7:4] == 1 && t.cmd == `READ) begin
          this.regs[t.addr[3:2]].avail = t.data[7:0];
        end
      end
    endtask

    task do_packet(int id);
      fmt_trans ot;
      mon_data_t it;
      bit[2:0] len;
      forever begin
        this.in_mbs[id].peek(it);
        ot = new();
        len = this.get_field_value(id, RW_LEN);
        // expected package length
        ot.length = len > 3 ? 32 : 4 << len;
        ot.data = new[ot.length];
        ot.ch_id = id;
        foreach(ot.data[m]) begin
          this.in_mbs[id].get(it);
          ot.data[m] = it.data;
        end
        this.out_mbs[id].put(ot);
      end
    endtask

    function int get_field_value(int id, mcdf_field_t f);
      case(f)
        RW_LEN: return regs[id].len;
        RW_PRIO: return regs[id].prio;
        RW_EN: return regs[id].en;
        RD_AVAIL: return regs[id].avail;
      endcase
    endfunction

    task do_reset();
      forever begin
        @(negedge intf.rstn);
        foreach(regs[i]) begin
          regs[i].len = 'h0;
          regs[i].prio = 'h3;
          regs[i].en = 'h1;
          regs[i].avail = 'h20;
        end
      end
    endtask

    function void set_interface(virtual mcdf_intf intf);
      if(intf == null)
        $error("interface handle is NULL, please check if target interface has been intantiated");
      else
        this.intf = intf;
    endfunction
  endclass

  class mcdf_checker;
    local string name;
    local int err_count;
    local int total_count;
    local int chnl_count[3];
    local virtual mcdf_intf intf;
    local mcdf_refmod refmod;
    local virtual chnl_intf chnl_vifs[3];
    mailbox #(mon_data_t) chnl_mbs[3];
    mailbox #(fmt_trans) fmt_mb;
    mailbox #(reg_trans) reg_mb;
    mailbox #(fmt_trans) exp_mbs[3];

    task do_channel_disable_check(int id);
        forever begin
            @(posedge intf.clk iff(intf.rstn===1'b1 && intf.mon_ck.chnl_en[id]===1'b0 && chnl_vifs[id].mon_ck.ch_valid===1'b1 && chnl_vifs[id].mon_ck.ch_ready===1'b1));
            this.err_count++;
            rpt_pkg::rpt_msg("[CHKERR]", $sformatf("ERROR! %0t channel[%0d] is disabled, but ch_ready is high when ch_valid is high", $time, id),rpt_pkg::ERROR,
            rpt_pkg::TOP,
            rpt_pkg::LOG);

        end
    endtask

    task do_arbiter_priority_check();
        bit req[3];
        bit [1:0] prio[3];
        bit [1:0] act_id, exp_id;
        int min_prio;
        int last_id = 2; 
        forever begin
             @(posedge intf.clk iff(intf.rstn===1'b1 && intf.mon_ck.f2a_id_req === 1'b1 && (intf.mon_ck.chnl_req[0]||intf.mon_ck.chnl_req[1]||intf.mon_ck.chnl_req[2]) ===1'b1));
            foreach(req[i])begin
                req[i] = intf.mon_ck.chnl_req[i];
                prio[i] = intf.mon_ck.chnl_prio[i];
            end

            @(posedge intf.clk);
            act_id = intf.mon_ck.a2f_id;

            // choose the min_prio of all channel
            min_prio = 3;
            foreach(req[i])begin
                if(req[i]&&prio[i]<min_prio)
                    min_prio = prio[i];
            end
            
            foreach(prio[k])begin
                int idx = (last_id + 1 + k) % 3;
                if(req[idx] && prio[idx] == min_prio)begin
                    exp_id = idx;
                    break;
                end
            end

            if(act_id !== exp_id)begin
                this.err_count++;
                rpt_pkg::rpt_msg("[ARBERR]",$sformatf("ERROR! %0t arbiter check faild: exp_id=%0d, act_id=%0d (req=%0b%0b%0b ,prio=%0d,%0d,%0d)",$time, exp_id, act_id, req[0], req[1], req[2], prio[0], prio[1],prio[2]),
                rpt_pkg::ERROR,
                rpt_pkg::TOP,
                rpt_pkg::LOG);
            end
            last_id = act_id;
        end
    endtask

    function new(string name="mcdf_checker");
      this.name = name;
      foreach(this.chnl_mbs[i]) this.chnl_mbs[i] = new();
      this.fmt_mb = new();
      this.reg_mb = new();
      this.refmod = new();
      foreach(this.refmod.in_mbs[i]) begin
        this.refmod.in_mbs[i] = this.chnl_mbs[i];
        this.exp_mbs[i] = this.refmod.out_mbs[i];
      end
      this.refmod.reg_mb = this.reg_mb;
      this.err_count = 0;
      this.total_count = 0;
      foreach(this.chnl_count[i]) this.chnl_count[i] = 0;
    endfunction

    function void set_interface(virtual mcdf_intf intf, virtual chnl_intf chnl_vifs[3]);
      if(intf == null)
        $error("interface handle is NULL, please check if target interface has been intantiated");
      else
        this.intf = intf;
      this.refmod.set_interface(intf);

      foreach(chnl_vifs[i]) begin
        if(chnl_vifs[i] == null)
            $error("chnl_vifs[%0d] is NULL", i);
        else
            this.chnl_vifs[i] = chnl_vifs[i];
      end
    endfunction

    task run();
      fork
        this.do_compare();
        this.refmod.run(); 
        this.do_channel_disable_check(0);
        this.do_channel_disable_check(1);
        this.do_channel_disable_check(2);
        this.do_arbiter_priority_check();
      join

    endtask

    task do_compare();
      fmt_trans expt, mont;
      bit cmp;
      forever begin
        this.fmt_mb.get(mont);
        this.exp_mbs[mont.ch_id].get(expt);
        cmp = mont.compare(expt);
        this.total_count++;
        this.chnl_count[mont.ch_id]++;
        if(cmp == 0) begin
          this.err_count++;
          rpt_pkg::rpt_msg("[CMPFAIL]",
            $sformatf("%0t %0dth times comparing but failed! MCDF monitored output packet is different with reference model output", $time, this.total_count),
            rpt_pkg::ERROR,
            rpt_pkg::TOP,
            rpt_pkg::LOG);
        end
        else begin
          rpt_pkg::rpt_msg("[CMPSUCD]",
            $sformatf("%0t %0dth times comparing and succeeded! MCDF monitored output packet is the same with reference model output", $time, this.total_count),
            rpt_pkg::INFO,
            rpt_pkg::HIGH);
        end
      end
    endtask

    function void do_report();
      string s;
      s = "\n---------------------------------------------------------------\n";
      s = {s, "CHECKER SUMMARY \n"};
      s = {s, $sformatf("total comparison count: %0d \n", this.total_count)};
      foreach(this.chnl_count[i]) s = {s, $sformatf(" channel[%0d] comparison count: %0d \n", i, this.chnl_count[i])};
      s = {s, $sformatf("total error count: %0d \n", this.err_count)};
      foreach(this.chnl_mbs[i]) begin
        if(this.chnl_mbs[i].num() != 0)
          s = {s, $sformatf("WARNING:: chnl_mbs[%0d] is not empty! size = %0d \n", i, this.chnl_mbs[i].num())};
      end
      if(this.fmt_mb.num() != 0)
          s = {s, $sformatf("WARNING:: fmt_mb is not empty! size = %0d \n", this.fmt_mb.num())};
      s = {s, "---------------------------------------------------------------\n"};
      rpt_pkg::rpt_msg($sformatf("[%s]",this.name), s, rpt_pkg::INFO, rpt_pkg::TOP);
    endfunction
  endclass

  class mcdf_env;
    chnl_agent chnl_agts[3];
    reg_agent reg_agt;
    fmt_agent fmt_agt;
    mcdf_checker chker;
    protected string name;

    function new(string name = "mcdf_env");
      this.name = name;
      this.chker = new();
      foreach(chnl_agts[i]) begin
        this.chnl_agts[i] = new($sformatf("chnl_agts[%0d]",i));
        this.chnl_agts[i].monitor.mon_mb = this.chker.chnl_mbs[i];
      end
      this.reg_agt = new("reg_agt");
      this.reg_agt.monitor.mon_mb = this.chker.reg_mb;
      this.fmt_agt = new("fmt_agt");
      this.fmt_agt.monitor.mon_mb = this.chker.fmt_mb;
      $display("%s instantiated and connected objects", this.name);
    endfunction

    virtual task run();
      $display($sformatf("*****************%s started********************", this.name));
      this.do_config();
      fork
        this.chnl_agts[0].run();
        this.chnl_agts[1].run();
        this.chnl_agts[2].run();
        this.reg_agt.run();
        this.fmt_agt.run();
        this.chker.run();
      join
    endtask

    virtual function void do_config();
    endfunction

    virtual function void do_report();
      this.chker.do_report();
    endfunction
  endclass

  class mcdf_base_test;
    chnl_generator chnl_gens[3];
    reg_generator reg_gen;
    fmt_generator fmt_gen;
    mcdf_env env;
    protected string name;
    protected virtual fmt_intf fmt_vif;

    function new(string name = "mcdf_base_test");
      this.name = name;
      this.env = new("env");

      foreach(this.chnl_gens[i]) begin
        this.chnl_gens[i] = new();
        this.env.chnl_agts[i].driver.req_mb = this.chnl_gens[i].req_mb;
        this.env.chnl_agts[i].driver.rsp_mb = this.chnl_gens[i].rsp_mb;
      end

      this.reg_gen = new();
      this.env.reg_agt.driver.req_mb = this.reg_gen.req_mb;
      this.env.reg_agt.driver.rsp_mb = this.reg_gen.rsp_mb;

      this.fmt_gen = new();
      this.env.fmt_agt.driver.req_mb = this.fmt_gen.req_mb;
      this.env.fmt_agt.driver.rsp_mb = this.fmt_gen.rsp_mb;

      $display("%s instantiated and connected objects", this.name);
    endfunction

    virtual task run();
      fork
        env.run();
      join_none
      rpt_pkg::rpt_msg("[TEST]",
        $sformatf("=====================%s AT TIME %0t STARTED=====================", this.name, $time),
        rpt_pkg::INFO,
        rpt_pkg::HIGH);
      this.do_reg();
      this.do_formatter();
      this.do_data();
      rpt_pkg::rpt_msg("[TEST]",
        $sformatf("=====================%s AT TIME %0t FINISHED=====================", this.name, $time),
        rpt_pkg::INFO,
        rpt_pkg::HIGH);
      this.do_report();
      $finish();
    endtask

    // do register configuration
    virtual task do_reg();
    endtask

    // do external formatter down stream slave configuration
    virtual task do_formatter();
    endtask

    // do data transition from 3 channel slaves
    virtual task do_data();
    endtask

    // do simulation summary
    virtual function void do_report();
      this.env.do_report();
      rpt_pkg::do_report();
    endfunction

    virtual function void set_interface(virtual chnl_intf ch0_vif
                                        ,virtual chnl_intf ch1_vif
                                        ,virtual chnl_intf ch2_vif
                                        ,virtual reg_intf reg_vif
                                        ,virtual fmt_intf fmt_vif
                                        ,virtual mcdf_intf mcdf_vif
                                      );
      this.env.chnl_agts[0].set_interface(ch0_vif);
      this.env.chnl_agts[1].set_interface(ch1_vif);
      this.env.chnl_agts[2].set_interface(ch2_vif);
      this.env.reg_agt.set_interface(reg_vif);
      this.env.fmt_agt.set_interface(fmt_vif);
      this.env.chker.set_interface(mcdf_vif, '{ch0_vif, ch1_vif, ch2_vif});

      this.fmt_vif = fmt_vif;
    endfunction

    virtual function bit diff_value(int val1, int val2, string id = "value_compare");
      if(val1 != val2) begin
        rpt_pkg::rpt_msg("[CMPERR]",
          $sformatf("ERROR! %s val1 %8x != val2 %8x", id, val1, val2),
          rpt_pkg::ERROR,
          rpt_pkg::TOP);
        return 0;
      end
      else begin
        rpt_pkg::rpt_msg("[CMPSUC]",
          $sformatf("SUCCESS! %s val1 %8x == val2 %8x", id, val1, val2),
          rpt_pkg::INFO,
          rpt_pkg::HIGH);
        return 1;
      end
    endfunction

    virtual task idle_reg();
      void'(reg_gen.randomize() with {cmd == `IDLE; addr == 0; data == 0;});
      reg_gen.start();
    endtask

    virtual task write_reg(bit[7:0] addr, bit[31:0] data);
      void'(reg_gen.randomize() with {cmd == `WRITE; addr == local::addr; data == local::data;});
      reg_gen.start();
    endtask

    virtual task read_reg(bit[7:0] addr, output bit[31:0] data);
      void'(reg_gen.randomize() with {cmd == `READ; addr == local::addr;});
      reg_gen.start();
      data = reg_gen.data;
    endtask
  endclass

  class mcdf_data_consistence_basic_test extends mcdf_base_test;
    function new(string name = "mcdf_data_consistence_basic_test");
      super.new(name);
    endfunction

    task do_reg();
      bit[31:0] wr_val, rd_val;
      // slv0 with len=8, prio=0, en=1
      wr_val = (1<<3)+(0<<1)+1;
      this.write_reg(`SLV0_RW_ADDR, wr_val);
      this.read_reg(`SLV0_RW_ADDR, rd_val);
      void'(this.diff_value(wr_val, rd_val, "SLV0_WR_REG"));

      // slv1 with len=16, prio=1, en=1
      wr_val = (2<<3)+(1<<1)+1;
      this.write_reg(`SLV1_RW_ADDR, wr_val);
      this.read_reg(`SLV1_RW_ADDR, rd_val);
      void'(this.diff_value(wr_val, rd_val, "SLV1_WR_REG"));

      // slv2 with len=32, prio=2, en=1
      wr_val = (3<<3)+(2<<1)+1;
      this.write_reg(`SLV2_RW_ADDR, wr_val);
      this.read_reg(`SLV2_RW_ADDR, rd_val);
      void'(this.diff_value(wr_val, rd_val, "SLV2_WR_REG"));

      // send IDLE command
      this.idle_reg();
    endtask

    task do_formatter();
      void'(fmt_gen.randomize() with {fifo == LONG_FIFO; bandwidth == HIGH_WIDTH;});
      fmt_gen.start();
    endtask

    task do_data();
      void'(chnl_gens[0].randomize() with {ntrans==100; ch_id==0; data_nidles==0; pkt_nidles==1; data_size==8;});
      void'(chnl_gens[1].randomize() with {ntrans==100; ch_id==1; data_nidles==1; pkt_nidles==4; data_size==16;});
      void'(chnl_gens[2].randomize() with {ntrans==100; ch_id==2; data_nidles==2; pkt_nidles==8; data_size==32;});
      fork
        chnl_gens[0].start();
        chnl_gens[1].start();
        chnl_gens[2].start();
      join
      #10us; // wait until all data haven been transfered through MCDF
    endtask
  endclass

 class mcdf_reg_write_read_test extends mcdf_base_test;
    function new(string name = "mcdf_reg_write_read_test");
        super.new(name);
    endfunction

    task do_reg();
        bit[7:0] rw_addrs[3] = '{`SLV0_RW_ADDR, `SLV1_RW_ADDR, `SLV2_RW_ADDR};
        bit[7:0] r_addrs[3]  = '{`SLV0_R_ADDR, `SLV1_R_ADDR, `SLV2_R_ADDR};
        bit[31:0] wr_vals[2] = '{32'h0000_002A, 32'h0000_0015}; // test data
        bit[31:0] rd_val;

        // 1. verify RW control register reset values (len=0, prio=3, en=1 -> 000_11_1-> 0x07)
        foreach(rw_addrs[i]) begin
            this.read_reg(rw_addrs[i],rd_val);
            // form mcdf_refmod::do_reset()
            void'(this.diff_value(32'h0000_0007, rd_val, $sformatf("SLV%0d_RW_RST",i)));
        end 
         
        // 2. Verify RO status registers reset dafault values(avail=0x20)
        foreach(r_addrs[i]) begin
            this.read_reg(r_addrs[i], rd_val);
            void'(this.diff_value(32'h0000_0020, rd_val, $sformatf("SLV%0d_R_RST",i)));
        end

        // 3. Test write and readback on all RW control registers
        foreach(rw_addrs[i]) begin
            foreach(wr_vals[j]) begin
                this.write_reg(rw_addrs[i], wr_vals[j]);
                this.read_reg(rw_addrs[i], rd_val);
                void'(this.diff_value(wr_vals[j], rd_val, $sformatf("SLV%0d_WR_RD_%0d",i,j)));
            end
        end
    endtask
 endclass

 class mcdf_reg_illegal_access_test extends mcdf_base_test;
    function new(string name = "mcdf_reg_illegal_access_test");
        super.new(name);
    endfunction

    task do_reg();
        bit[7:0] rw_addrs[3]  = '{`SLV0_RW_ADDR, `SLV1_RW_ADDR, `SLV2_RW_ADDR};
        bit[7:0] r_addrs[3]   = '{`SLV0_R_ADDR, `SLV1_R_ADDR, `SLV2_R_ADDR};
        bit[7:0] illegal_addrs[2]   = '{8'h20, 8'h30};
        bit[31:0] wr_val, rd_val;

        // 1. Write 1s to reserved bits [31:6] fo control registers. 
        // Expected: reserved bits remain 0, only valid bits [5:0] are updataed.
        wr_val = 32'hFFFF_FFFF;
        foreach(rw_addrs[i]) begin
            this.write_reg(rw_addrs[i], wr_val);
            this.read_reg(rw_addrs[i], rd_val);
            void'(this.diff_value(32'h0000_003F, rd_val, $sformatf("SLV%0d_RW_reserved",i)));
        end

        // 2.Attempt to write to RO status registers.
        // Expected: write is ignored, value remains reset default 0x20.
        wr_val = 32'h1234_5678;
        foreach(r_addrs[i]) begin
            this.write_reg(r_addrs[i], wr_val);
            this.read_reg(r_addrs[i], rd_val);
            void'(this.diff_value(32'h0000_0020, rd_val, $sformatf("SLV%0d_RO_write",i)));
        end


        // 3.Read and write illegal registers addresses.
        // Expected: readback is 0 and does not corrupt DUT.
        wr_val = 32'hDEAD_BEEF;
        foreach(illegal_addrs[i]) begin
            this.write_reg(illegal_addrs[i], wr_val);
            this.read_reg(illegal_addrs[i], rd_val);
            void'(this.diff_value(32'h0000_0000, rd_val, $sformatf("ILLEGAL_ADDR_%2x",i)));
        end

        // 4.Restore normal configuration for subsequent data transfer check.
        // slv0: len=8,  prio=0, en=1;
        // slv1: len=16, prio=1, en=1;
        // slv2: len=32, prio=2, en=1;
        this.write_reg(`SLV0_RW_ADDR, (1<<3)+(0<<1)+1);
        this.write_reg(`SLV1_RW_ADDR, (2<<3)+(1<<1)+1);
        this.write_reg(`SLV2_RW_ADDR, (3<<3)+(2<<1)+1);

        this.idle_reg();
    endtask

    // Configure formatter and send normal data to verify MCDF still works properly.
    task do_formatter();
        void'(fmt_gen.randomize() with{fifo == LONG_FIFO; bandwidth == HIGH_WIDTH;});
        fmt_gen.start();
    endtask

    task do_data;
        void'(chnl_gens[0].randomize() with{ntrans==10; ch_id==0; data_nidles==0;pkt_nidles==1; data_size==8;});
        void'(chnl_gens[1].randomize() with{ntrans==10; ch_id==1; data_nidles==1;pkt_nidles==4; data_size==16;});
        void'(chnl_gens[2].randomize() with{ntrans==10; ch_id==2; data_nidles==2;pkt_nidles==8; data_size==32;});
        fork
            chnl_gens[0].start();
            chnl_gens[1].start();
            chnl_gens[2].start();
        join
        #10us;
    endtask
 endclass

 class mcdf_channel_disable_test extends mcdf_base_test;
  function new(string name = "mcdf_channel_disable_test");
    super.new(name);
  endfunction

  task do_reg();
    bit[31:0] wr_val, rd_val;

    // slv0 with len=8, prio=0, en=0;
    wr_val = (1<<3)+(0<<1)+0;
    this.write_reg(`SLV0_RW_ADDR, wr_val);
    this.read_reg(`SLV0_RW_ADDR, rd_val);
    void'(this.diff_value(wr_val, rd_val, "SLV0_WR_REG"));

    // slv1
    wr_val = (2<<3)+(1<<1)+0;
    this.write_reg(`SLV1_RW_ADDR, wr_val);
    this.read_reg(`SLV1_RW_ADDR, rd_val);
    void'(this.diff_value(wr_val, rd_val, "SLV1_WR_REG"));

    // slv2
    wr_val = (3<<3)+(2<<1)+0;
    this.write_reg(`SLV2_RW_ADDR, wr_val);
    this.read_reg(`SLV2_RW_ADDR, rd_val);
    void'(this.diff_value(wr_val, rd_val, "SLV2_WR_REG"));

    this.idle_reg();
  endtask

  task do_formatter();
    void'(fmt_gen.randomize() with {fifo == LONG_FIFO; bandwidth == HIGH_WIDTH;});
    fmt_gen.start();
  endtask

  task do_data();
    bit[31:0] rd_val, wr_val;
    void'(chnl_gens[0].randomize() with{ntrans==100;ch_id==0;data_nidles==0;pkt_nidles==1;data_size==8;});
    void'(chnl_gens[1].randomize() with{ntrans==100;ch_id==1;data_nidles==1;pkt_nidles==4;data_size==16;});
    void'(chnl_gens[2].randomize() with{ntrans==100;ch_id==2;data_nidles==2;pkt_nidles==8;data_size==32;});
    fork
        chnl_gens[0].start();
        chnl_gens[1].start();
        chnl_gens[2].start();    
        begin
            #1us;
            this.read_reg(`SLV0_R_ADDR, rd_val);
            void'(this.diff_value(32'h0000_0020, rd_val, "SLV0_R_fifo"));
            this.read_reg(`SLV1_R_ADDR, rd_val);
            void'(this.diff_value(32'h0000_0020, rd_val, "SLV1_R_fifo"));
            this.read_reg(`SLV2_R_ADDR, rd_val);
            void'(this.diff_value(32'h0000_0020, rd_val, "SLV2_R_fifo"));

            // open the channels   
            wr_val = (1<<3)+(0<<1)+1;
            this.write_reg(`SLV0_RW_ADDR, wr_val);
            this.read_reg(`SLV0_RW_ADDR, rd_val);
            void'(this.diff_value(wr_val, rd_val, "SLV0_WR_REG"));

            wr_val = (2<<3)+(1<<1)+1;
            this.write_reg(`SLV1_RW_ADDR, wr_val);
            this.read_reg(`SLV1_RW_ADDR, rd_val);
            void'(this.diff_value(wr_val, rd_val, "SLV1_WR_REG"));

            wr_val = (3<<3)+(2<<1)+1;
            this.write_reg(`SLV2_RW_ADDR, wr_val);
            this.read_reg(`SLV2_RW_ADDR, rd_val);
            void'(this.diff_value(wr_val, rd_val, "SLV2_WR_REG"));

            this.idle_reg();
        end 
    join
    #10us;

  endtask
 endclass

 class mcdf_arbiter_priority_test extends mcdf_base_test;
    function new(string name="mcdf_arbiter_priority_test");
        super.new(name);
    endfunction

    task do_reg();
        bit[31:0] wr_val, rd_val;
        //chnl0
        wr_val = (1<<3)+(2<<1)+1;
        this.write_reg(`SLV0_RW_ADDR, wr_val);
        this.read_reg(`SLV0_RW_ADDR, rd_val);
        void'(this.diff_value(wr_val, rd_val, "SLV0_WR_priority"));
        //chnl1
        wr_val = (1<<3)+(1<<1)+1;
        this.write_reg(`SLV1_RW_ADDR, wr_val);
        this.read_reg(`SLV1_RW_ADDR, rd_val);
        void'(this.diff_value(wr_val, rd_val, "SLV1_WR_priority"));
        //chnl2
        wr_val = (1<<3)+(0<<1)+1;
        this.write_reg(`SLV2_RW_ADDR, wr_val);
        this.read_reg(`SLV2_RW_ADDR, rd_val);
        void'(this.diff_value(wr_val, rd_val, "SLV2_WR_priority"));

        this.idle_reg();
    endtask

    task do_formatter();
        void'(fmt_gen.randomize() with {fifo == LONG_FIFO; bandwidth == HIGH_WIDTH;});
        fmt_gen.start();
    endtask

    task do_data();
        bit[31:0] rd_val, wr_val;
        void'(chnl_gens[0].randomize() with{ntrans==50;ch_id==0;data_nidles==0;pkt_nidles==1;data_size==8;});
        void'(chnl_gens[1].randomize() with{ntrans==50;ch_id==1;data_nidles==0;pkt_nidles==1;data_size==8;});
        void'(chnl_gens[2].randomize() with{ntrans==50;ch_id==2;data_nidles==0;pkt_nidles==1;data_size==8;});

        fork
            chnl_gens[0].start();
            chnl_gens[1].start();
            chnl_gens[2].start();    
        join
        #10us;

        wr_val = (1<<3)+(0<<1)+1;
        this.write_reg(`SLV0_RW_ADDR, wr_val);
        this.read_reg(`SLV0_RW_ADDR, rd_val);
        void'(this.diff_value(wr_val, rd_val, "SLV0_WR_priority"));

        wr_val = (1<<3)+(0<<1)+1;
        this.write_reg(`SLV1_RW_ADDR, wr_val);
        this.read_reg(`SLV1_RW_ADDR, rd_val);
        void'(this.diff_value(wr_val, rd_val, "SLV1_WR_priority"));

        wr_val = (1<<3)+(0<<1)+1;
        this.write_reg(`SLV2_RW_ADDR, wr_val);
        this.read_reg(`SLV2_RW_ADDR, rd_val);
        void'(this.diff_value(wr_val, rd_val, "SLV2_WR_priority"));

        this.idle_reg();
        fork
            chnl_gens[0].start();
            chnl_gens[1].start();
            chnl_gens[2].start();
        join
        #10us;
    endtask
 endclass

 class mcdf_formatter_length_test extends mcdf_base_test;
    rand bit[2:0] chnl_len[3];
    rand int pkt_len[3];

    function new(string name = "mcdf_formatter_length_test");
        super.new(name);
    endfunction

    task do_reg();
        bit[31:0] wr_val, rd_val;
        foreach(chnl_len[i]) begin
            chnl_len[i] = $urandom_range(0,7);
            pkt_len[i] = (chnl_len[i] >3) ? 32 : (4<<chnl_len[i]);
        end

        wr_val = (chnl_len[0]<<3)+(0<<1)+1;
        this.write_reg(`SLV0_RW_ADDR, wr_val);
        this.read_reg(`SLV0_RW_ADDR, rd_val);
        void'(this.diff_value(wr_val, rd_val, "SLV0_WR_formatter_length"));

        wr_val = (chnl_len[1]<<3)+(1<<1)+1;
        this.write_reg(`SLV1_RW_ADDR, wr_val);
        this.read_reg(`SLV1_RW_ADDR, rd_val);
        void'(this.diff_value(wr_val, rd_val, "SLV1_WR_formatter_length"));

        wr_val = (chnl_len[2]<<3)+(2<<1)+1;
        this.write_reg(`SLV2_RW_ADDR, wr_val);
        this.read_reg(`SLV2_RW_ADDR, rd_val);
        void'(this.diff_value(wr_val, rd_val, "SLV2_WR_formatter_length"));

        this.idle_reg();
    endtask

    task do_formatter();
        void'(fmt_gen.randomize() with{fifo == LONG_FIFO; bandwidth == HIGH_WIDTH;});
        fmt_gen.start();
    endtask

    task do_data();
        bit[31:0] wr_val, rd_val;
        void'(chnl_gens[0].randomize() with{ntrans==50; ch_id==0; data_nidles==0; pkt_nidles==1; data_size==pkt_len[0];});
        void'(chnl_gens[1].randomize() with{ntrans==50; ch_id==1; data_nidles==0; pkt_nidles==1; data_size==pkt_len[1];});
        void'(chnl_gens[2].randomize() with{ntrans==50; ch_id==2; data_nidles==0; pkt_nidles==1; data_size==pkt_len[2];});

        fork
            chnl_gens[0].start();
            chnl_gens[1].start();
            chnl_gens[2].start();
        join
        #10us;
        this.idle_reg();
    endtask

 endclass

 class mcdf_formatter_grant_test extends mcdf_base_test;
    function new(string name = "mcdf_formatter_grant_test");
        super.new(name);
    endfunction

    task do_reg;
        bit[31:0] wr_val, rd_val;

        wr_val = (3<<3)+(0<<1)+1;
        this.write_reg(`SLV0_RW_ADDR, wr_val);
        this.read_reg(`SLV0_RW_ADDR, rd_val);
        void'(this.diff_value(wr_val, rd_val, $sformatf("SLV0_RW_formatter_grant")));

        wr_val = (3<<3)+(1<<1)+1;
        this.write_reg(`SLV1_RW_ADDR, wr_val);
        this.read_reg(`SLV1_RW_ADDR, rd_val);
        void'(this.diff_value(wr_val, rd_val, $sformatf("SLV1_RW_formatter_grant")));

        wr_val = (3<<3)+(2<<1)+1;
        this.write_reg(`SLV2_RW_ADDR, wr_val);
        this.read_reg(`SLV2_RW_ADDR, rd_val);
        void'(this.diff_value(wr_val, rd_val, $sformatf("SLV2_RW_formatter_grant")));

        this.idle_reg();
    endtask

    task do_formatter;
        void'(fmt_gen.randomize() with{fifo ==  SHORT_FIFO; bandwidth == LOW_WIDTH;});
        this.fmt_gen.start();
    endtask

    task do_data();
        int delay_cnt = 0;
        int clk_cnt = 0;

        void'(chnl_gens[0].randomize() with{ntrans==100;ch_id==0;data_nidles==0;pkt_nidles==1;data_size==32;});
        void'(chnl_gens[1].randomize() with{ntrans==100;ch_id==1;data_nidles==0;pkt_nidles==1;data_size==32;});
        void'(chnl_gens[2].randomize() with{ntrans==100;ch_id==2;data_nidles==0;pkt_nidles==1;data_size==32;});

        fork
            begin
                fork
                    chnl_gens[0].start();
                    chnl_gens[1].start();
                    chnl_gens[2].start();

                    while(delay_cnt < 10) begin
                        clk_cnt = 0;
                        @(posedge fmt_vif.mon_ck.fmt_req);
                        while(fmt_vif.mon_ck.fmt_grant != 1'b1) begin
                            @(posedge fmt_vif.clk);
                            clk_cnt++;
                        end
                        if(clk_cnt>=2)
                            delay_cnt++;
                    end
                join_any
                disable fork;
            end
        join
        #20us;
    endtask
 endclass
endpackage
