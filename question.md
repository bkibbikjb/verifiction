# lab2\_TB4

Q1 ⭐ interface chnl\_intf(input clk, input rstn); 里，为什么 clk 和 rstn 写成端口，而 ch\_data、ch\_valid 这些写在 interface 内部？L315 的 chnl\_intf chnl0\_if(.\*); 里，.\* 具体连了什么？

二、initiator（L36–83）

Q2 ⭐ L39：local virtual chnl\_intf intf; 里的 virtual 去掉行不行？为什么 class 里必须用 virtual interface？

Q3 ⭐⭐ L37–39 的三个成员都加了 local。如果在 chnl\_basic\_test 里直接写 agent\[0].init.idle\_cycles = 2;，会发生什么？这和 L46 的 set\_idle\_cycles() 有什么关系？

Q4 ⭐⭐ L69：wait(intf.ch\_ready === 1'b1)。如果 ch\_ready 是 X，=== 和 == 分别返回什么？什么情况下 ch\_ready 会是 X？（提示：看 slave\_fifo.sv:27 和复位之前的指针。）

三、generator（L88–108）

Q5 ⭐ 心算：agent2 发出的第 11 笔数据，t.data 是多少（写成 16 进制）？

Q6 ⭐⭐⭐ L100 的 t = new(); 每调用一次 get\_trans() 就执行一次。假设有人觉得浪费，把它挪到 function new 里只创建一次，那么：

**(a) DUT 收到的数据会出错吗？**

(b) 队列 trans\[$] 里存的内容会变成什么样？

四、agent（L113–139）

Q7 ⭐⭐⭐ L137 在发完所有数据后又调用了一次 chnl\_idle()。在 burst\_test（idle\_cycles=0）中删掉这一行，**DUT 会多收到数据吗？会的话，收到的是什么？**

五、test（L144–261）

Q8 ⭐⭐ L191：set\_idle\_cycles($urandom\_range(1, 3))。这个随机值是每笔数据随机一次，还是每个 agent 随机一次？**同一个 agent** 发 200 笔数据时，间隔会变吗？

Q9 ⭐⭐⭐ fifo\_full\_test（L224–260）：

(a) L230 为什么要用 join\_none，不能用 join？

(b) L242 执行 disable fork\_all\_run 之后，为什么还要在 L245–249 再调用一次 chnl\_idle()？不调用会怎样？

六、顶层（L268–345）

Q10 ⭐⭐ L305–309 的复位：0\~10ns 之间 rstn 是什么值？为什么 test 要先等 @(posedge rstn)，再等 10 个时钟（L336–337）才开始发数据？

附加题 ⭐⭐⭐：三个 test 依次运行（L338–340），中间没有重新复位。burst\_test 发出的第一笔数据，和 basic\_test 发出的第一笔数据，值一样吗？如果以后加 checker，按数据值来判断对错，这会带来什么隐患？

**Q3 ⭐⭐⭐** L140 去掉 `local::`，变成 `ch_id == ch_id;`。还能编译吗？3 个通道发出的数据会变成什么样？（提示：trans 和 generator 里**都**有一个叫 `ch_id` 的变量，不加 `local::` 时，这个名字指的是谁？）

**Q4 ⭐⭐** 动手题。看 L230–234 的注释要求：“包与包之间的空闲是 [3:5]”。再看 L22 现在写的约束。两者一致吗？请你**修改代码**，然后用下面的命令跑仿真，在 Transcript 里检查打印出来的 `pkt_nidles` 是否都落在 3～5：

**Q5 ⭐⭐⭐** 注释说“每个通道发 **200 个数据**”。可是 `ntrans=200` 被用在 `repeat(ntrans) send_trans()` 里（L132），实际每个通道发了多少个**数据**？代码和注释哪个对？

# lab3_TB1

**Q1 ⭐** `ch_id=1`、`pkt_id=3` 的包，`data[2]` 是多少？

**Q2 ⭐⭐** L19 去掉 `soft`，变成 `ch_id == 0;`。agent1 的 generator 调用 `randomize() with {ch_id == 1;}` 会怎样？

**Q3 ⭐⭐⭐** L140 去掉 `local::`，变成 `ch_id == ch_id;`。还能编译吗？3 个通道发出的数据会变成什么样？（提示：trans 和 generator 里**都**有一个叫 `ch_id` 的变量，不加 `local::` 时，这个名字指的是谁？）

**Q4 ⭐⭐** 动手题。看 L230–234 的注释要求：“包与包之间的空闲是 [3:5]”。再看 L22 现在写的约束。两者一致吗？请你**修改代码**，然后用下面的命令跑仿真，在 Transcript 里检查打印出来的 `pkt_nidles` 是否都落在 3～5：

**Q5 ⭐⭐⭐** 注释说“每个通道发 **200 个数据**”。可是 `ntrans=200` 被用在 `repeat(ntrans) send_trans()` 里（L132），实际每个通道发了多少个**数据**？代码和注释哪个对？

**Q6⭐⭐⭐问题：**

看这几行：

local static int obj_id = 0;                        // L10
function new();  this.obj_id++;  endfunction        // L26
s = {s, $sformatf("obj_id = %0d: \n", this.obj_id)}; // L46，在 sprint() 里

还有 clone 里的 TODO（L37–38）：

> Could we put `c.obj_id = this.obj_id` here? and why?

- **(a)** `static` 的变量是**每个对象各有一份**，还是**所有对象共享一份**？
- **(b)** generator 先打印 req，等收到回复后再打印 rsp。req 和它对应的 rsp，打印出来的 obj_id 是同一个值吗？req 打印的 obj_id 真的是"**这个 req 自己**的编号"吗？提示：打印的时候 obj_id 已经被谁加过了？
- **(c)** 回答 TODO：clone 里能不能写 `c.obj_id = this.obj_id`？写了会怎样？
- **(d)** 如果想让**每个对象都有自己的编号**，代码应该怎么改？提示：需要再加一个**非 static** 的变量。


