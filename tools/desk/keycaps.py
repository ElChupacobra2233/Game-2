"""ANSI keyboard geometry and legends. Key positions are measured in standard units."""
def keyboard():
    deck = [
        [('ESC',1),('',1),*['F%d'%i for i in range(1,5)],('',.5),*['F%d'%i for i in range(5,9)],('',.5),*['F%d'%i for i in range(9,13)]],
        list('`1234567890-=')+[('BACK',2)],
        [('TAB',1.5)]+list('QWERTYUIOP[]')+[('\\',1.5)],
        [('CAPS',1.75)]+list("ASDFGHJKL;'")+[('ENTER',2.25)],
        [('SHIFT',2.25)]+list('ZXCVBNM,./')+[('SHIFT',2.75)],
        [('CTRL',1.25),('SYS',1.25),('ALT',1.25),(' ',6.25),('ALT',1.25),('SYS',1.25),('MENU',1.25),('CTRL',1.25)],
    ]
    aux = [
        ['PRT','SCR','PAU'],
        ['INS','HOME','PG↑'],
        ['DEL','END','PG↓'],
        [],
        ['', '↑'],
        list('←↓→')
    ]
    keypad = [[],['NUM','/','*','−'],['7','8','9',('+',1,2)],['4','5','6'],
              ['1','2','3',('↲',1,2)],[('0',2),'.']]
    for y in range(6):
        column=0
        for start,row in zip([0,15.35,18.7],[deck[y],aux[y],keypad[y]]):
            x=start
            for spec in row:
                if isinstance(spec,str):
                    label,w,h=spec,1,1
                else:
                    label,w=spec[:2]
                    h=spec[2] if len(spec)>2 else 1
                if label:
                    modifier = len(label)>1 or h>1 or (y>0 and x>=15 and x<18.7)
                    yield (x+w*.5,y+(h-1)*.5,w,h,label,modifier,column)
                    column+=1
                x+=w
