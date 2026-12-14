program test_cb_mtd
  use cb_callsigns
  use packjt77, only: pack77
  use packjt77var, only: unpack77var
  use ft8_mod1, only: mycall,hiscall
  implicit none
  character(len=12), parameter :: valid_calls(*) = [character(len=12) :: &
    '1A1','1AT106','26AT101','161XZ085','001AB123','1AT1000','999ZZ/ZZ', &
    '205PAT101','205PAT102','1ABC123','14PAT101','999ZZZ/ZZ']
  character(len=12), parameter :: invalid_calls(*) = [character(len=12) :: &
    '','26AT','205PAT','K1ABC','D44AG','CQ','26AT1000','205PAT1000','1AT?', &
    '1234AT1','1ABCD1','1AT/ABC','1AT/A','<...>']
  character(len=37) :: msg,decoded
  character(len=77) :: bits
  integer :: i,j,i3,n3,bad
  logical :: ok
  mycall='1AT106'
  hiscall='26AT101'
  call fillhashvar(1,.false.)
  call fillhashvar(1,.true.)
  do i=1,size(invalid_calls)
    if(is_complete_cb_callsign(invalid_calls(i))) stop 1
  enddo
  do i=1,size(valid_calls)
    if(.not.is_complete_cb_callsign(valid_calls(i))) stop 2
    do j=1,4
      select case(j)
      case(1)
        msg='CQ '//trim(valid_calls(i))
      case(2)
        msg='<1AT106> '//trim(valid_calls(i))
      case(3)
        msg='<1AT106> '//trim(valid_calls(i))//' RR73'
      case(4)
        msg=trim(valid_calls(i))//' <26AT101>'
      end select
      if(.not.is_cb_type4_message(msg)) stop 3
      i3=-1
      n3=-1
      call pack77(msg,i3,n3,bits)
      call unpack77var(bits,1,decoded,ok,1)
      if(.not.ok .or. decoded/=msg) then
        print *, 'round trip failed: ',msg,' -> ',decoded,ok,i3
        stop 4
      endif
      bad=0
      call chkfalse8var(decoded,i3,n3,bad,0,.false._1)
      if(bad/=0) stop 5
      ! This exception must never revive a CRC/quality failure.
      bad=1
      call chkfalse8var(decoded,i3,n3,bad,0,.false._1)
      if(bad/=1) stop 6
    enddo
  enddo
  if(is_cb_type4_message('CQ 26AT')) stop 7
  if(is_cb_type4_message('<...> <...>')) stop 8
  if(is_cb_type4_message('<1AT106> 26AT101 GARBAGE')) stop 9
  if(is_cb_type4_message('CQ 26AT101 EXTRA')) stop 10
  ! Verify 9-char CB pair (205PAT101 <-> 205PAT102, which collide in hash12=1333
  ! but are distinct in hash22) through Type 4 and Type 1 double-hash QSO steps.
  mycall='205PAT101'
  hiscall='205PAT102'
  call fillhashvar(1,.false.)
  call fillhashvar(1,.true.)
  do j=1,6
    select case(j)
    case(1)
      msg='CQ 205PAT102'
    case(2)
      msg='<205PAT101> 205PAT102'
    case(3)
      msg='<205PAT101> <205PAT102> -07'
    case(4)
      msg='<205PAT101> <205PAT102> R-07'
    case(5)
      msg='<205PAT101> 205PAT102 RR73'
    case(6)
      msg='<205PAT101> 205PAT102 73'
    end select
    i3=-1
    n3=-1
    call pack77(msg,i3,n3,bits)
    call unpack77var(bits,1,decoded,ok,1)
    if(.not.ok .or. decoded/=msg) then
      print *, '9-char CB round trip failed: ',msg,' -> ',decoded,ok,i3
      stop 12
    endif
    bad=0
    call chkfalse8var(decoded,i3,n3,bad,0,.false._1)
    if(bad/=0) then
      print *, '9-char CB plausibility rejected: ',msg,i3,bad
      stop 13
    endif
  enddo
  ! Verify interoperability with standard amateur callsign D44AG.
  mycall='205PAT101'
  hiscall='D44AG'
  call fillhashvar(1,.false.)
  call fillhashvar(1,.true.)
  msg='<205PAT101> D44AG -07'
  i3=-1; n3=-1
  call pack77(msg,i3,n3,bits)
  call unpack77var(bits,1,decoded,ok,1)
  if(.not.ok .or. decoded/=msg) stop 14
  ! Preserve the original rejection of implausible amateur-style type 4 calls.
  msg='CQ 53HDFKJEASD'
  i3=-1
  n3=-1
  call pack77(msg,i3,n3,bits)
  call unpack77var(bits,1,decoded,ok,1)
  if(ok) stop 11
  print *, 'CB type 4 & 9-char type 1 packing, unpacking and plausibility checks passed'
end program
