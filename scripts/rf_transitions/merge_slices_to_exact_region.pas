{==============================================================================}
{ Скрипт: MergeSlicesToExactRegion.pas                                         }
{ Назначение: Слияние ступенчатых прямоугольников/Fills в один монолитный      }
{             Solid Region с точным сохранением всех размеров 1:1.             }
{==============================================================================}

Function MinVal(A, B : Integer) : Integer;
Begin
    If A < B Then Result := A Else Result := B;
End;

Function MaxVal(A, B : Integer) : Integer;
Begin
    If A > B Then Result := A Else Result := B;
End;

Procedure MergeSelectedSlicesToRegion;
Var
    Board       : IPCB_Board;
    Iterator    : IPCB_BoardIterator;
    Prim        : IPCB_Primitive;
    Fill        : IPCB_Fill;
    Track       : IPCB_Track;
    NewRegion   : IPCB_Region;
    Contour     : IPCB_Contour;
    TargetLayer : Integer;
    TargetNet   : IPCB_Net;
    
    // Массивы для хранения точных координат каждого сегмента
    Slice_X1    : Array[0..500] Of Integer;
    Slice_X2    : Array[0..500] Of Integer;
    Slice_Y1    : Array[0..500] Of Integer;
    Slice_Y2    : Array[0..500] Of Integer;
    Slice_Obj   : Array[0..500] Of IPCB_Primitive;
    Count       : Integer;
    
    i, j        : Integer;
    TempC       : Integer;
    TempObj     : IPCB_Primitive;
Begin
    Board := PCBServer.GetCurrentPCBBoard;
    If Board = Nil Then
    Begin
        ShowMessage('Ошибка: Откройте файл платы (*.PcbDoc)!');
        Exit;
    End;

    Count := 0;
    TargetLayer := 1;
    TargetNet := Nil;

    // 1. Собираем координаты всех выделенных кусочков
    Iterator := Board.BoardIterator_Create;
    Iterator.AddFilter_ObjectSet(MkSet(eFillObject, eTrackObject));
    Iterator.AddFilter_LayerSet(AllLayers);

    Prim := Iterator.FirstPCBObject;
    While Prim <> Nil Do
    Begin
        If Prim.Selected Then
        Begin
            TargetLayer := Prim.Layer;
            If Prim.Net <> Nil Then TargetNet := Prim.Net;

            If Prim.ObjectId = eFillObject Then
            Begin
                Fill := Prim;
                Slice_X1[Count] := MinVal(Fill.X1Location, Fill.X2Location);
                Slice_X2[Count] := MaxVal(Fill.X1Location, Fill.X2Location);
                Slice_Y1[Count] := MinVal(Fill.Y1Location, Fill.Y2Location);
                Slice_Y2[Count] := MaxVal(Fill.Y1Location, Fill.Y2Location);
                Slice_Obj[Count] := Prim;
                Inc(Count);
            End
            Else If Prim.ObjectId = eTrackObject Then
            Begin
                Track := Prim;
                Slice_X1[Count] := MinVal(Track.X1, Track.X2);
                Slice_X2[Count] := MaxVal(Track.X1, Track.X2);
                Slice_Y1[Count] := MinVal(Track.Y1, Track.Y2) - (Track.Width Div 2);
                Slice_Y2[Count] := MaxVal(Track.Y1, Track.Y2) + (Track.Width Div 2);
                Slice_Obj[Count] := Prim;
                Inc(Count);
            End;
        End;
        Prim := Iterator.NextPCBObject;
    End;
    Board.BoardIterator_Destroy(Iterator);

    If Count < 2 Then
    Begin
        ShowMessage('Выделите как минимум 2 объекта (Fills / Tracks)! Найдено: ' + IntToStr(Count));
        Exit;
    End;

    // 2. Сортируем кусочки слева направо по оси X
    For i := 0 To Count - 2 Do
    Begin
        For j := i + 1 To Count - 1 Do
        Begin
            If Slice_X1[j] < Slice_X1[i] Then
            Begin
                TempC := Slice_X1[i]; Slice_X1[i] := Slice_X1[j]; Slice_X1[j] := TempC;
                TempC := Slice_X2[i]; Slice_X2[i] := Slice_X2[j]; Slice_X2[j] := TempC;
                TempC := Slice_Y1[i]; Slice_Y1[i] := Slice_Y1[j]; Slice_Y1[j] := TempC;
                TempC := Slice_Y2[i]; Slice_Y2[i] := Slice_Y2[j]; Slice_Y2[j] := TempC;
                TempObj := Slice_Obj[i]; Slice_Obj[i] := Slice_Obj[j]; Slice_Obj[j] := TempObj;
            End;
        End;
    End;

    // 3. Строим точный математический контур периметра (1:1)
    Contour := PCBServer.PCBContourFactory;

    // Левый торец
    Contour.AddPoint(Slice_X1[0], Slice_Y1[0]);
    Contour.AddPoint(Slice_X1[0], Slice_Y2[0]);

    // Верхняя кромка слева направо со ступеньками
    For i := 0 To Count - 1 Do
    Begin
        Contour.AddPoint(Slice_X2[i], Slice_Y2[i]);
        If i < Count - 1 Then
        Begin
            If (Slice_Y2[i+1] <> Slice_Y2[i]) Or (Slice_X1[i+1] <> Slice_X2[i]) Then
                Contour.AddPoint(Slice_X1[i+1], Slice_Y2[i+1]);
        End;
    End;

    // Правый торец
    Contour.AddPoint(Slice_X2[Count - 1], Slice_Y1[Count - 1]);

    // Нижняя кромка справа налево со ступеньками
    For i := Count - 1 Downto 0 Do
    Begin
        Contour.AddPoint(Slice_X1[i], Slice_Y1[i]);
        If i > 0 Then
        Begin
            If (Slice_Y1[i-1] <> Slice_Y1[i]) Or (Slice_X2[i-1] <> Slice_X1[i]) Then
                Contour.AddPoint(Slice_X2[i-1], Slice_Y1[i-1]);
        End;
    End;

    // 4. Создаем монолитный Solid Region и удаляем старые кусочки
    PCBServer.PreProcess;
    Try
        NewRegion := PCBServer.PCBObjectFactory(eRegionObject, 1, 1);
        NewRegion.SetOutlineContour(Contour);
        NewRegion.Layer := TargetLayer;
        If TargetNet <> Nil Then NewRegion.Net := TargetNet;

        Board.AddPCBObject(NewRegion);

        For i := 0 To Count - 1 Do
        Begin
            Board.RemovePCBObject(Slice_Obj[i]);
        End;

        NewRegion.Selected := True;
    Finally
        PCBServer.PostProcess;
    End;

    // Обновляем вид платы
    Client.SendMessage('PCB:Zoom', 'Action=Redraw', 255, Client.CurrentView);
End;