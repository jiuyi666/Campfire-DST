using System;
using System.Drawing;
using System.Collections.Generic;
using System.Windows.Forms;

public sealed class InventoryEntry
{
    public string key {get;set;}
    public string title {get;set;}
    public string detail {get;set;}
    public int amount {get;set;}
}

internal sealed class InventoryWindow : Form
{
    readonly Label name, heading, progress, hint;
    readonly ListView list;
    readonly Color ink=Color.FromArgb(41,44,43), cream=Color.FromArgb(255,252,243);
    readonly Color green=Color.FromArgb(34,91,79), rust=Color.FromArgb(168,70,37);
    public string Role {get; private set;}
    public string Summary {get{return progress.Text;}}
    public int Count {get{return list.Items.Count;}}
    public string First {get{return list.Items.Count==0?"":list.Items[0].Text;}}
    private Label LabelAt(int x,int y,int w,int h,int px,bool bold)
    {
        var label=new Label{Left=x,Top=y,Width=w,Height=h,ForeColor=ink,UseMnemonic=false,AutoEllipsis=true,
            Font=new Font("Microsoft YaHei UI",px,bold?FontStyle.Bold:FontStyle.Regular,GraphicsUnit.Pixel)};
        Controls.Add(label);
        return label;
    }
    internal InventoryWindow(bool hidden)
    {
        ClientSize=new Size(380,516);
        BackColor=Color.FromArgb(246,240,224);
        FormBorderStyle=FormBorderStyle.FixedSingle;
        MaximizeBox=false;
        MinimizeBox=false;
        ShowInTaskbar=false;
        AutoScaleMode=AutoScaleMode.None;
        StartPosition=FormStartPosition.Manual;
        if(hidden)Location=new Point(-5000,-5000);
        DoubleBuffered=true;
        name=LabelAt(19,16,195,36,21,true);
        heading=LabelAt(204,22,158,26,13,false);
        heading.TextAlign=ContentAlignment.TopRight;
        progress=LabelAt(19,59,342,47,15,true);
        hint=LabelAt(19,110,342,45,13,false);
        list=new ListView{Left=18,Top=161,Width=344,Height=306,View=View.Details,FullRowSelect=true,
            BackColor=cream,ForeColor=ink,BorderStyle=BorderStyle.None,HeaderStyle=ColumnHeaderStyle.Nonclickable,
            Font=new Font("Microsoft YaHei UI",14,FontStyle.Regular,GraphicsUnit.Pixel),MultiSelect=false};
        list.Columns.Add("随身物品",145);
        list.Columns.Add("数量",53,HorizontalAlignment.Center);
        list.Columns.Add("状态",120,HorizontalAlignment.Right);
        Controls.Add(list);
        var foot=LabelAt(19,480,348,28,12,false);
        foot.Text="跟随游戏更新  ·  只读，查看时队友会继续行动";
        foot.ForeColor=Color.FromArgb(102,103,92);
        KeyPreview=true;
        KeyDown+=delegate(object sender,KeyEventArgs e){if(e.KeyCode==Keys.Escape)Close();};
    }
    string previous="";
    internal void Sync(string role,ActorState actor)
    {
        Role=role;
        bool male=role=="lin";
        var tint=male?green:rust;
        Text=name.Text=(male?"林野":"小满")+"的背包";
        name.ForeColor=tint;
        var rows=actor.inventory??new InventoryEntry[0];
        heading.Text=rows.Length+" 类物品  ·  口粮 "+actor.snacks+" 份";
        var task=String.IsNullOrEmpty(actor.progress)?actor.aim:actor.progress;
        progress.Text=String.IsNullOrWhiteSpace(task)?"正在"+actor.label:task;
        bool blocked=!String.IsNullOrWhiteSpace(actor.problem);
        hint.Text=blocked?actor.problem:!String.IsNullOrEmpty(actor.aim)?actor.label+"  ·  "+actor.aim:
            !String.IsNullOrEmpty(actor.last)&&actor.last!=task?"上次  "+actor.last:"当前  "+actor.label;
        hint.ForeColor=blocked?rust:tint;
        var builder=new System.Text.StringBuilder(role);
        foreach(var row in rows)builder.Append('|').Append(row.key).Append(':').Append(row.title).Append(':').Append(row.amount).Append(':').Append(row.detail);
        var signature=builder.ToString();
        if(previous==signature)return;
        previous=signature;
        list.BeginUpdate();
        try
        {
            int top=list.TopItem==null?0:list.TopItem.Index;
            list.Items.Clear();
            foreach(var entry in rows)
            {
                var row=new ListViewItem(new[]{entry.title,entry.amount.ToString(),entry.detail??""});
                if(!String.IsNullOrEmpty(entry.detail))row.ForeColor=tint;
                list.Items.Add(row);
            }
            if(rows.Length==0)list.Items.Add("现在背包是空的");
            if(top>0&&list.Items.Count>top)list.TopItem=list.Items[top];
        }
        finally{list.EndUpdate();}
    }
}
