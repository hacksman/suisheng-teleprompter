import AppKit

// 文稿提取、断行和跟读对齐的离线测试，不打开麦克风。在仓库根目录运行。
// 用法：check                      只跑内置用例
//      check 稿件.md 识别记录.txt   另外回放一份识别记录，检查能否跟到最后一行
// 识别记录每行四列，用空格分隔：片段开始秒数、时间标签、第三列（不使用）、该片段目前识别出的全部文字。
@main struct Check {
    static func main() throws {
        let font = NSFont.systemFont(ofSize:38,weight:.semibold)

        // Markdown 只取「提词器版」小节，跳过拍摄提示、备注和表格。
        let sample = Script.extract(try String(contentsOfFile:"Examples/第一次用随声提词-口播稿.md",encoding:.utf8))
        precondition(sample.hasPrefix("大家好") && sample.hasSuffix("可以试试看。"))
        precondition(!sample.contains("拍摄提示") && !sample.contains("备注") && !sample.contains("剪辑") && !sample.contains("|"))
        precondition(sample.split(separator:"\n").count == 7)
        // 没有小节标题时读全文，同样去掉 Markdown 标记。
        precondition(Script.extract("# 标题\n> 提示\n第一句，**重点**。\n[链接文字](https://example.com)\n") == "第一句，重点。\n链接文字")
        // 字幕去掉序号、时间码和标签，兼容 CRLF 与 WebVTT。
        precondition(Script.extract("1\r\n00:00:00,000 --> 00:00:01,000\r\n500\r\n\r\n2\r\n00:00:01,000 --> 00:00:02,000\r\n<i>条视频</i>") == "500\n条视频")
        precondition(Script.extract("WEBVTT\n\nintro\n00:00.000 --> 00:01.000\n第一句\n\n00:01.000 --> 00:02.500\n<v 主持人>第二句</v>") == "第一句\n第二句")
        precondition(Script.title(URL(fileURLWithPath:"/tmp/2026-12-14-新选题-口播稿.md")) == "新选题")
        // 阿拉伯数字按中文读法对齐。
        precondition(Tokens.parse("500 条") == Tokens.parse("五百条"))

        // 断行后每个字只属于一行，行与行首尾相接。
        let layout = Layout(sample,width:650,font:font)
        precondition(layout.lines.first?.start == 0 && layout.lines.last?.end == layout.tokens.count)
        precondition(zip(layout.lines,layout.lines.dropFirst()).allSatisfy { $0.end == $1.start })

        // 跟读：无关的话不动；读完一句停在句末；明确重读会退回；手动定位后忽略旧的识别结果。
        var f = Follower(layout.tokens)
        f.hear("今天晚上我们吃饭吧",start:0)
        precondition(f.cursor == 0)
        let first = "大家好今天给你看一个我自己在用的小工具"
        f.hear(first,start:1)
        precondition(f.cursor == Tokens.parse(first).count)
        f.hear(first + "它是一个会跟着你说话",start:1)
        let here = f.cursor
        precondition(here > Tokens.parse(first).count)
        f.hear(first + "它是一个会跟着你说话大家好今天给你看",start:1)
        precondition(f.cursor < here)
        f.seek(0)
        f.hear(first + "它是一个会跟着你说话大家好今天给你看",start:1)
        precondition(f.cursor == 0)
        print("通过：文稿提取、字幕、数字读法、断行、跟读与重读")

        guard CommandLine.arguments.count > 2 else { return }
        let script = Layout(Script.extract(try String(contentsOfFile:CommandLine.arguments[1],encoding:.utf8)),width:650,font:font)
        var replay = Follower(script.tokens)
        var transitions = 0, prior = -1
        for row in try String(contentsOfFile:CommandLine.arguments[2],encoding:.utf8).split(separator:"\n") {
            let parts = row.split(separator:" ",maxSplits:3)
            guard parts.count == 4,let t = Double(parts[0]) else { continue }
            replay.hear(String(parts[3]),start:t)
            let index = script.index(at:replay.cursor)
            if index != prior {
                print(parts[1],index,script.lines[index].text)
                prior = index
                transitions += 1
            }
        }
        print("matched",replay.cursor,"/",script.tokens.count,"lines",transitions,"/",script.lines.count)
        precondition(prior == script.lines.count - 1)
    }
}
