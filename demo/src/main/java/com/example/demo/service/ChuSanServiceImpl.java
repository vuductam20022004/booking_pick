package com.example.demo.service;

import com.example.demo.dto.request.ChuSanLoginRequest;
import com.example.demo.dto.request.ChuSanRegisterRequest;
import com.example.demo.dto.response.ChuSanLoginResponse;
import com.example.demo.entity.ChuSan;
import com.example.demo.exception.BusinessException;
import com.example.demo.exception.ErrorCode;
import com.example.demo.exception.ResourceNotFoundException;
import com.example.demo.repository.ChuSanRepository;
import com.example.demo.security.JwtTokenProvider;
import com.example.demo.service.iservice.IChuSanService;
import org.springframework.security.crypto.password.PasswordEncoder;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

import java.util.Date;
import java.util.List;

@Service
public class ChuSanServiceImpl implements IChuSanService {

    private final ChuSanRepository chuSanRepository;
    private final PasswordEncoder passwordEncoder;
    private final JwtTokenProvider jwtTokenProvider;

    public ChuSanServiceImpl(ChuSanRepository chuSanRepository,
                             PasswordEncoder passwordEncoder,
                             JwtTokenProvider jwtTokenProvider) {
        this.chuSanRepository = chuSanRepository;
        this.passwordEncoder = passwordEncoder;
        this.jwtTokenProvider = jwtTokenProvider;
    }

    @Override
    public ChuSanLoginResponse login(ChuSanLoginRequest request) {
        // Không dùng findByEmailAndMatKhau nữa: mật khẩu đã hash nên không thể
        // so sánh bằng câu WHERE. Phải lấy theo email rồi đối chiếu qua encoder.
        ChuSan chuSan = chuSanRepository.findByEmail(request.getEmail())
                .orElseThrow(() -> new BusinessException(ErrorCode.INVALID_CREDENTIALS));

        if (!passwordEncoder.matches(request.getPassword(), chuSan.getMatKhau())) {
            throw new BusinessException(ErrorCode.INVALID_CREDENTIALS);
        }

        String token = jwtTokenProvider.generateOwnerToken(chuSan.getId(), chuSan.getEmail());

        return new ChuSanLoginResponse(token, chuSan.getId(), chuSan.getEmail(), chuSan.getFullName());
    }

    @Override
    @Transactional
    public void register(ChuSanRegisterRequest request) {
        if (chuSanRepository.existsByEmail(request.getEmail())) {
            throw new BusinessException(ErrorCode.EMAIL_EXISTED, "Email đã tồn tại");
        }
        if (chuSanRepository.existsByPhone(request.getPhone())) {
            throw new BusinessException(ErrorCode.PHONE_EXISTED);
        }

        ChuSan chuSan = new ChuSan();
        chuSan.setFullName(request.getFullName());
        chuSan.setEmail(request.getEmail());
        chuSan.setPhone(request.getPhone());
        // Hash BCrypt, không còn lưu mật khẩu thô vào DB.
        chuSan.setMatKhau(passwordEncoder.encode(request.getPassword()));
        chuSan.setDiaChi(request.getDiaChi());
        chuSan.setNgayTao(new Date());

        chuSanRepository.save(chuSan);
    }

    @Override
    public ChuSan getById(Long id) {
        return chuSanRepository.findById(id)
                .orElseThrow(() -> new ResourceNotFoundException(ErrorCode.CHU_SAN_NOT_FOUND));
    }

    @Override
    public List<ChuSan> getAll() {
        return chuSanRepository.findAll();
    }
}
