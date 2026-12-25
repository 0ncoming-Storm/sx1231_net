pragma SPARK_Mode (On);
--  'Old appears inside a conditional postcondition; this legality pragma
--  does not affect the proof.
pragma Unevaluated_Use_Of_Old (Allow);

package SX1231_Net.Dedupe is

   --  A frame is a duplicate when its Src and Session_Id match a tracked
   --  peer and its Seq is at most Duplicate_Window - 1 slots behind
   --  Last_Seq in modular 256 arithmetic: distance 0 .. 15. A frame from
   --  the same Src but a different Session_Id is always a new frame
   --  regardless of Seq (the peer rebooted and restarted at Seq 0).
   Duplicate_Window : constant := 16;

   type Dedupe_Result is (New_Frame, Duplicate);

   --  True when Seq is inside the duplicate window behind Last_Seq.
   function Is_Duplicate (Last_Seq : U8; Seq : U8) return Boolean is
     (Last_Seq - Seq < U8 (Duplicate_Window));

   --  Query the dedupe table for (Src, Session, Seq) without modifying
   --  it. An unknown peer or unknown session yields False.
   function Is_Duplicate
     (T       : SX1231_Net.Peer_Table;
      Src     : U8;
      Session : U8;
      Seq     : U8) return Boolean
   with Pre => SX1231_Net.Peer_Table_Invariant (T),
        Post =>
          Is_Duplicate'Result =
            (for some I in SX1231_Net.Peer_Array'Range =>
               T.Entries (I).Used
               and then T.Entries (I).Src = Src
               and then T.Entries (I).Session_Id = Session
               and then Is_Duplicate (T.Entries (I).Last_Seq, Seq));

   --  Record a received (Src, Session, Seq) triple without checking for
   --  a duplicate. Updates the existing (Src, Session) peer, fills the
   --  first unused slot, or (when full) replaces the Next_Evict slot and
   --  advances Next_Evict cyclically. (The name is Record_Peer because
   --  Record is an Ada reserved word.)
   procedure Record_Peer
     (T       : in out SX1231_Net.Peer_Table;
      Src     : U8;
      Session : U8;
      Seq     : U8)
   with Pre => SX1231_Net.Peer_Table_Invariant (T),
        Post =>
          SX1231_Net.Peer_Table_Invariant (T)
          and then
            (for some I in SX1231_Net.Peer_Array'Range =>
               T.Entries (I).Used
               and then T.Entries (I).Src = Src
               and then T.Entries (I).Session_Id = Session
               and then T.Entries (I).Last_Seq = Seq);

   --  Record a received (Src, Session, Seq) triple and report whether it
   --  is new. A duplicate leaves the table unchanged. A new frame updates
   --  the existing (Src, Session) peer, fills the first unused slot, or
   --  (when full) replaces the Next_Evict slot and advances Next_Evict
   --  cyclically.
   procedure Check_And_Update
     (T       : in out SX1231_Net.Peer_Table;
      Src     : U8;
      Session : U8;
      Seq     : U8;
      Res     : out Dedupe_Result)
   with Pre => SX1231_Net.Peer_Table_Invariant (T),
        Post =>
          SX1231_Net.Peer_Table_Invariant (T)
          and then
            (if Res = Duplicate then
                T = T'Old
             else
                (for some I in SX1231_Net.Peer_Array'Range =>
                   T.Entries (I).Used
                   and then T.Entries (I).Src = Src
                   and then T.Entries (I).Session_Id = Session
                   and then T.Entries (I).Last_Seq = Seq));

end SX1231_Net.Dedupe;
