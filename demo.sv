module queue_fifo;
    int q[$];

    function void write(int x);
        if(q.size()==4)
            $display("write %0d :full,dropped",x);
        else begin
            q.push_back(x);
            $display("write %0d :ok, size = %0d",x ,q.size());
        end
    endfunction

    function void read();
        int d;
        if(q.size()==0) begin
            $display("read: empty");
            return -1;
        end
        d = q.pop_front();
        $display("read %0d,size = %0d", d, q.size());
        return d;
    endfunction

    initial begin
        for (int i = 1;i<=6;i++)
            write(i);
        repeat(2) void`(read());
        while(q.size() > 0)
            void`(read());
        void`(read());
    end
endmodule